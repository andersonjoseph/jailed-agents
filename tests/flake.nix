{
  nixConfig = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
  };

  inputs.jailed-agents.url = "path:..";

  outputs =
    { jailed-agents, nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
    in
    {
      packages.${system} = {
        default = jailed-agents.lib.${system}.makeJailedAgent {
          name = "env-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          env = {
            MY_TEST_VAR = "hello";
            ANOTHER_VAR = "world";
          };
        };

        tools-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "tools-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
        };

        nix-enabled-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "nix-enabled-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          enableNix = true;
        };

        nixconfig-readonly-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "nixconfig-readonly-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          nixConfigDir = "/tmp/jailed-agents-nixconfig-test";
        };

        nixconfig-writable-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "nixconfig-writable-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          nixConfigDir = {
            path = "/tmp/jailed-agents-nixconfig-test";
            writable = true;
          };
        };

        git-worktree-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "git-worktree-test";
          pkg = pkgs.git;
          configPaths = [ ];
          enableGitWorktrees = true;
        };

        git-worktree-create-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "git-worktree-create-test";
          pkg = pkgs.git;
          configPaths = [ ];
          enableGitWorktrees = {
            enable = true;
            dir = "~/jailed-agents-wt-create-test";
          };
        };

        git-worktree-gitconfig-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "git-worktree-gitconfig-test";
          pkg = pkgs.git;
          configPaths = [ ];
          enableGitWorktrees = {
            enable = true;
            mountGitConfig = true;
          };
        };

        fwd-env-uppercase = jailed-agents.lib.${system}.makeJailedAgent {
          name = "fwd-env-uppercase";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          fwdEnv = [ "PKG_CONFIG_PATH" ];
        };

        headless-env-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "headless-env-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
        };

        fwd-env-mixedcase = jailed-agents.lib.${system}.makeJailedAgent {
          name = "fwd-env-mixedcase";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          fwdEnv = [ "anthropicApiKey" ];
        };

        open-urls-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "open-urls-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          extraJailOptions = [ jailed-agents.lib.${system}.openUrls ];
        };

        # covers the preconfigured builder path (extraJailOptions on makeJailedOpencode)
        open-urls-preconfigured-test = jailed-agents.lib.${system}.makeJailedOpencode {
          extraJailOptions = [ jailed-agents.lib.${system}.openUrls ];
        };

        opencode2-claude-code-test = jailed-agents.lib.${system}.makeJailedOpencode2 {
          enableClaudeCode = true;
        };

        # covers the enableOpenUrls flag
        open-urls-flag-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "open-urls-flag-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          enableOpenUrls = true;
        };

        browse-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "browse-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          enableBrowse = true;
        };

        browse-override-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "browse-override-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          enableBrowse = true;
          browsePkg = pkgs.writeShellScriptBin "browse" "echo custom-browse";
        };

        proxy-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "proxy-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          allowedDomains = [ "github.com" ];
        };

        proxy-internal-test = jailed-agents.lib.${system}.makeJailedAgent {
          name = "proxy-internal-test";
          pkg = pkgs.bashInteractive;
          configPaths = [ ];
          allowedInternalDomains = [ "localhost" ];
        };

        proxy-local-fixture =
          let
            response = pkgs.writeShellScriptBin "proxy-local-response" ''
              printf 'HTTP/1.1 200 OK\r\nContent-Length: 7\r\nConnection: close\r\n\r\nfixture'
            '';
          in
          pkgs.writeShellScriptBin "proxy-local-fixture" ''
            exec ${pkgs.lib.getExe pkgs.socat} TCP-LISTEN:18080,bind=127.0.0.1,reuseaddr,fork \
              EXEC:${pkgs.lib.getExe response}
          '';
      };
    };
}
