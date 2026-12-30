{
  makePreconfiguredAgent,
  llm-agents,
  pkgs,
  system,
  jail,
}:
let
  defaultSettings = pkgs.writeText "jailed-antigravity-cli-settings.json" (
    builtins.toJSON {
      permissions.allow = [ "read_file(/nix/store)" ];
    }
  );

  makeAntigravityCli = makePreconfiguredAgent {
    defaultName = "jailed-antigravity-cli";
    defaultPkg = llm-agents.packages.${system}.antigravity-cli;
    defaultExtraPkgs = [ pkgs.xdg-utils ];
    configPaths = [ ];
  };
in
{
  geminiDir ? "~/.local/share/jailed-antigravity-cli",
  extraJailOptions ? [ ],
  ...
}@args:
let
  resolvedGeminiDir =
    if !builtins.isString geminiDir || geminiDir == "" then
      throw "makeJailedAntigravityCli: geminiDir must be a non-empty path string"
    else if geminiDir == "~" then
      ''"$HOME"''
    else if pkgs.lib.hasPrefix "~/" geminiDir then
      ''"$HOME/"${pkgs.lib.escapeShellArg (pkgs.lib.removePrefix "~/" geminiDir)}''
    else
      pkgs.lib.escapeShellArg geminiDir;

  mountGeminiDir = jail.combinators.add-runtime ''
    _antigravityMountGeminiDir() {
      local dir
      dir=${resolvedGeminiDir}
      (
        umask 077
        ${pkgs.coreutils}/bin/mkdir -p -- "$dir/antigravity-cli" "$dir/config"
      )
      if [ ! -e "$dir/antigravity-cli/settings.json" ] && [ ! -L "$dir/antigravity-cli/settings.json" ]; then
        ${pkgs.coreutils}/bin/install -m 600 -- ${defaultSettings} "$dir/antigravity-cli/settings.json"
      fi
      RUNTIME_ARGS+=(
        --bind "$dir/antigravity-cli" "$HOME/.gemini/antigravity-cli"
        --bind "$dir/config" "$HOME/.gemini/config"
      )
    }
    _antigravityMountGeminiDir
  '';
in
makeAntigravityCli (
  removeAttrs args [ "geminiDir" ]
  // {
    extraJailOptions = [ mountGeminiDir ] ++ extraJailOptions;
  }
)
