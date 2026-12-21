{
  inputs,
  pkgs,
  ...
}: let
  llmAgents = inputs.llm-agents-nix.packages.${pkgs.stdenv.hostPlatform.system};
in {
  imports = [
    ../../profiles/base/wsl.nix
    ../../profiles/home/cli.nix
    ../../modules/system/docker.nix
  ];

  time.timeZone = "Asia/Shanghai";

  home-manager.users.zine.home.packages = [
    llmAgents.antigravity-cli
  ];

  system.stateVersion = "26.05";
}
