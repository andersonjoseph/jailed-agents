{
  description = "Secure Nix sandbox for LLM agents - Run AI coding agents in isolated environments with controlled access";

  nixConfig = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    jail-nix.url = "sourcehut:~alexdavid/jail.nix";
    llm-agents.url = "github:numtide/llm-agents.nix";
    flake-utils.url = "github:numtide/flake-utils";
    jailed-proxy = {
      url = "github:andersonjoseph/jailed-proxy";
      flake = false;
    };
  };

  outputs =
    {
      nixpkgs,
      jail-nix,
      llm-agents,
      flake-utils,
      jailed-proxy,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
        jail = jail-nix.lib.init pkgs;
        commonPkgs = with pkgs; [
          bashInteractive
          curl
          wget
          jq
          git
          which
          ripgrep
          gnugrep
          gawkInteractive
          ps
          findutils
          gzip
          unzip
          gnutar
          diffutils
          gnused
        ];

        commonJailOptions = with jail.combinators; [
          network
          time-zone
          no-new-session
        ];

        commonJailOptionsNoNetwork = with jail.combinators; [
          time-zone
          no-new-session
        ];

        nixDaemonAccess = {
          readwriteDirs = [ "/nix/var/nix/daemon-socket" ];
          readonlyDirs = [ "/etc/nix/nix.conf" ];
          pkgs = [ pkgs.nix ];
        };

        openUrls = import ./lib/open-urls.nix {
          inherit
            jail
            pkgs
            ;
        };

        browse-pkg = pkgs.callPackage ./packages/browse.nix { };
        jailed-proxy-pkg = pkgs.callPackage ./packages/jailed-proxy.nix { src = jailed-proxy; };

        makeJailedAgent =
          {
            name,
            pkg,
            configPaths,
            extraPkgs ? [ ],
            extraReadwriteDirs ? [ ],
            extraReadonlyDirs ? [ ],
            env ? { },
            enableNix ? false,
            fwdEnv ? [ ],
            enableGitWorktrees ? { },
            enableOpenUrls ? false,
            enableBrowse ? false,
            browsePkg ? browse-pkg,
            nixConfigDir ? null,
            allowedDomains ? null,
            allowedInternalDomains ? [ ],
            baseJailOptions ? null,
            basePackages ? commonPkgs,
            extraJailOptions ? [ ],
          }:
          let
            proxy = import ./lib/proxy.nix {
              inherit
                pkgs
                jail
                name
                jailed-proxy-pkg
                allowedDomains
                allowedInternalDomains
                ;
            };
            resolvedBaseJailOptions =
              if baseJailOptions != null then
                baseJailOptions
              else if proxy.enabled then
                commonJailOptionsNoNetwork
              else
                commonJailOptions;

            # Resolved form of `nixConfigDir`: null, or { path, writable }.
            resolvedNixConfigDir =
              if nixConfigDir == null then
                null
              else if builtins.isString nixConfigDir then
                {
                  path = nixConfigDir;
                  writable = false;
                }
              else if builtins.isAttrs nixConfigDir then
                if nixConfigDir ? path then
                  {
                    inherit (nixConfigDir) path;
                    writable = nixConfigDir.writable or false;
                  }
                else
                  throw "nixConfigDir attrset requires a 'path' attribute"
              else
                throw "nixConfigDir must be null, a path string, or an attrset { path, writable }";

            gitWorktrees = import ./lib/git-worktrees.nix {
              inherit pkgs jail enableGitWorktrees;
            };

            readonlyDirs =
              extraReadonlyDirs
              ++ pkgs.lib.optionals enableNix nixDaemonAccess.readonlyDirs
              ++ pkgs.lib.optional (
                resolvedNixConfigDir != null && !resolvedNixConfigDir.writable
              ) resolvedNixConfigDir.path;
            readwriteDirs =
              extraReadwriteDirs
              ++ pkgs.lib.optionals enableNix nixDaemonAccess.readwriteDirs
              ++ pkgs.lib.optional (
                resolvedNixConfigDir != null && resolvedNixConfigDir.writable
              ) resolvedNixConfigDir.path
              ++ pkgs.lib.optionals enableBrowse [
                "~/.local/share/browse"
                "~/.local/state/browse"
              ]
              ++ gitWorktrees.readwriteDirs;
            extraPackages =
              extraPkgs
              ++ pkgs.lib.optionals enableNix nixDaemonAccess.pkgs
              ++ pkgs.lib.optionals enableBrowse [ browsePkg ];

            guardedJail =
              pkg':
              let
                jailed = jail name pkg' (
                  with jail.combinators;
                  (
                    resolvedBaseJailOptions
                    ++ pkgs.lib.optionals enableOpenUrls [ openUrls ]
                    ++ extraJailOptions
                    ++ (map (p: readonly (noescape p)) readonlyDirs)
                    ++ pkgs.lib.optionals enableNix [ (defer (ro-bind "/nix" "/nix")) ]
                    ++ [ mount-cwd ]
                    ++ (map (p: readwrite (noescape p)) (configPaths ++ readwriteDirs))
                    ++ [ (add-pkg-deps basePackages) ]
                    ++ [ (add-pkg-deps extraPackages) ]
                    ++ (map try-fwd-env fwdEnv)
                    ++ (pkgs.lib.mapAttrsToList set-env env)
                    ++ gitWorktrees.perms
                    ++ proxy.perms
                  )
                );
              in
              pkgs.writeShellApplication {
                inherit name;
                text = ''
                  export TERM="''${TERM:-dumb}"
                  export LANG="''${LANG:-C.UTF-8}"
                  export PATH="''${PATH:-/bin}"
                  if [ -z "''${HOME:-}" ]; then
                    unset HOME
                    HOME=~
                    export HOME
                  fi
                  exec "${jailed}/bin/${name}" "$@"
                '';
              }
              // pkgs.lib.optionalAttrs (pkg' ? man) { inherit (pkg') man; }
              // pkgs.lib.optionalAttrs (pkg' ? shellPath) { inherit (pkg') shellPath; }
              // pkgs.lib.optionalAttrs (pkg' ? override) {
                override = overrideFn: guardedJail (pkg'.override overrideFn);
              };
          in
          guardedJail pkg;

        makePreconfiguredAgent =
          {
            defaultName,
            defaultPkg,
            configPaths,
            defaultExtraPkgs ? [ ],
            defaultEnv ? { },
            defaultExtraJailOptions ? [ ],
          }:
          {
            name ? defaultName,
            pkg ? defaultPkg,
            extraPkgs ? [ ],
            extraJailOptions ? [ ],
            extraReadwriteDirs ? [ ],
            extraReadonlyDirs ? [ ],
            env ? { },
            enableNix ? false,
            fwdEnv ? [ ],
            enableGitWorktrees ? { },
            enableOpenUrls ? false,
            enableBrowse ? false,
            browsePkg ? browse-pkg,
            nixConfigDir ? null,
            allowedDomains ? null,
            allowedInternalDomains ? [ ],
            baseJailOptions ? null,
            basePackages ? commonPkgs,
          }:
          makeJailedAgent {
            extraPkgs = defaultExtraPkgs ++ extraPkgs;
            env = defaultEnv // env;
            extraJailOptions = defaultExtraJailOptions ++ extraJailOptions;
            inherit
              name
              pkg
              allowedDomains
              allowedInternalDomains
              enableOpenUrls
              enableBrowse
              browsePkg
              extraReadwriteDirs
              extraReadonlyDirs
              enableNix
              fwdEnv
              enableGitWorktrees
              nixConfigDir
              baseJailOptions
              basePackages
              configPaths
              ;
          };

        agents = import ./lib/agents {
          inherit
            makePreconfiguredAgent
            llm-agents
            pkgs
            system
            jail
            ;
        };

      in
      {
        lib = {
          inherit
            commonJailOptions
            openUrls
            ;

          inherit makeJailedAgent;
          inherit (agents)
            makeJailedClaudeCode
            makeJailedCodex
            makeJailedCrush
            makeJailedGoose
            makeJailedHermesAgent
            makeJailedOmp
            makeJailedOpencode
            makeJailedOpencode2
            makeJailedPi
            makeJailedVibe
            ;

          internals = {
            inherit jail;
          };
        };

        packages = {
          browse = browse-pkg;
          jailed-proxy = jailed-proxy-pkg;
          jailed-claude-code = agents.makeJailedClaudeCode { };
          jailed-codex = agents.makeJailedCodex { };
          jailed-crush = agents.makeJailedCrush { };
          jailed-goose = agents.makeJailedGoose { };
          jailed-hermes-agent = agents.makeJailedHermesAgent { };
          jailed-omp = agents.makeJailedOmp { };
          jailed-opencode = agents.makeJailedOpencode { };
          jailed-opencode2 = agents.makeJailedOpencode2 { };
          jailed-pi = agents.makeJailedPi { };
          jailed-vibe = agents.makeJailedVibe { };
        };

        formatter = pkgs.nixfmt;

        devShells.default = pkgs.mkShell {
          packages = [
            pkgs.nixd
            pkgs.nixfmt
            pkgs.statix
            (agents.makeJailedOpencode {
              extraPkgs = [
                pkgs.nixd
                pkgs.nixfmt
                pkgs.statix
              ];
            })
          ];
        };
      }
    );
}
