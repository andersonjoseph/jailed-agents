{
  pkgs,
  jail,
  name,
  jailed-proxy-pkg,
  allowedDomains,
  allowedInternalDomains,
}:
let
  enabled = allowedDomains != null || allowedInternalDomains != [ ];
  allowlistEntries =
    (if allowedDomains == null then [ ] else allowedDomains)
    ++ map (entry: "internal ${entry}") allowedInternalDomains;
  allowlist = pkgs.writeText "jailed-proxy-allowlist-${name}" (
    (pkgs.lib.concatStringsSep "\n" allowlistEntries) + "\n"
  );
in
{
  inherit enabled;
  perms = pkgs.lib.optionals enabled (
    with jail.combinators;
    [
      (add-pkg-deps [ pkgs.socat ])
      (runtime-deep-ro-bind "/etc/ssl")
      (add-runtime ''
        PROXY_DIR="$(${pkgs.coreutils}/bin/mktemp -d "''${XDG_RUNTIME_DIR:-''${TMPDIR:-/tmp}}/jailed-proxy.XXXXXX")"
        PROXY_SOCKET="$PROXY_DIR/proxy.sock"
        PROXY_LOG="$PROXY_DIR/proxy.log"
        ${pkgs.lib.getExe jailed-proxy-pkg} --allowlist-file ${pkgs.lib.escapeShellArg (toString allowlist)} --socket "$PROXY_SOCKET" >/dev/null 2>"$PROXY_LOG" &
        PROXY_PID=$!
        PROXY_READY=0
        for _ in {1..100}; do
          if ! kill -0 "$PROXY_PID" 2>/dev/null; then
            break
          fi
          if ${pkgs.gnugrep}/bin/grep -qE 'msg=ready|INFO ready' "$PROXY_LOG" 2>/dev/null; then
            PROXY_READY=1
            break
          fi
          ${pkgs.coreutils}/bin/sleep 0.05
        done
        if [ "$PROXY_READY" -ne 1 ]; then
          ${pkgs.coreutils}/bin/cat "$PROXY_LOG" >&2 || true
          exit 1
        fi
        RUNTIME_ARGS+=(--ro-bind "$PROXY_SOCKET" /tmp/.jailed-proxy.sock)
      '')
      (add-cleanup ''
        if [ -n "''${PROXY_PID:-}" ]; then
          kill "$PROXY_PID" 2>/dev/null || true
          wait "$PROXY_PID" 2>/dev/null || true
        fi
        if [ -n "''${PROXY_DIR:-}" ]; then
          ${pkgs.coreutils}/bin/rm -rf "$PROXY_DIR"
        fi
      '')
      (set-env "HTTP_PROXY" "http://127.0.0.1:3128")
      (set-env "HTTPS_PROXY" "http://127.0.0.1:3128")
      (set-env "http_proxy" "http://127.0.0.1:3128")
      (set-env "https_proxy" "http://127.0.0.1:3128")
      (set-env "NODE_USE_ENV_PROXY" "1")
      (wrap-entry (entry: ''
        ${pkgs.lib.getExe pkgs.socat} TCP-LISTEN:3128,bind=127.0.0.1,fork UNIX-CONNECT:/tmp/.jailed-proxy.sock >/dev/null 2>&1 &
        SOCAT_READY=0
        for _ in {1..100}; do
          if (exec 3<>/dev/tcp/127.0.0.1/3128) 2>/dev/null; then
            SOCAT_READY=1
            break
          fi
          ${pkgs.coreutils}/bin/sleep 0.02
        done
        if [ "$SOCAT_READY" -ne 1 ]; then
          echo "jailed-proxy bridge did not become ready" >&2
          exit 1
        fi
        exec ${entry}
      ''))
    ]
  );
}
