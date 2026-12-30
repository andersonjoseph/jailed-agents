{
  makePreconfiguredAgent,
  llm-agents,
  pkgs,
  system,
  jail,
}:
{
  makeJailedAntigravityCli = import ./antigravity-cli.nix {
    inherit
      makePreconfiguredAgent
      llm-agents
      pkgs
      system
      jail
      ;
  };
  makeJailedClaudeCode = import ./claude-code.nix {
    inherit makePreconfiguredAgent llm-agents system;
  };
  makeJailedCodex = import ./codex.nix {
    inherit makePreconfiguredAgent llm-agents system;
  };
  makeJailedCrush = import ./crush.nix {
    inherit makePreconfiguredAgent llm-agents system;
  };
  makeJailedGoose = import ./goose.nix {
    inherit makePreconfiguredAgent llm-agents system;
  };
  makeJailedHermesAgent = import ./hermes-agent.nix {
    inherit makePreconfiguredAgent llm-agents system;
  };
  makeJailedOmp = import ./omp.nix {
    inherit
      makePreconfiguredAgent
      llm-agents
      pkgs
      system
      jail
      ;
  };
  makeJailedOpencode = import ./opencode.nix {
    inherit
      makePreconfiguredAgent
      llm-agents
      pkgs
      system
      ;
  };
  makeJailedOpencode2 = import ./opencode2.nix {
    inherit
      makePreconfiguredAgent
      llm-agents
      pkgs
      system
      ;
  };
  makeJailedPi = import ./pi.nix {
    inherit makePreconfiguredAgent llm-agents system;
  };
  makeJailedVibe = import ./vibe.nix {
    inherit makePreconfiguredAgent llm-agents system;
  };
}
