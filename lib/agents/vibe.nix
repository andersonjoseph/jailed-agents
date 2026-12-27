{
  makePreconfiguredAgent,
  llm-agents,
  system,
}:
makePreconfiguredAgent {
  defaultName = "jailed-vibe";
  defaultPkg = llm-agents.packages.${system}.mistral-vibe;
  configPaths = [ "~/.vibe" ];
}
