{
  config,
  lib,
  ...
}: let
  cfg = config.my.easytier;
  peers = import ../shared/easytier-peers.nix;
in {
  imports = [../shared/easytier.nix];

  sops.templates."easytier.toml".restartUnits = ["easytier-default.service"];

  services.easytier = {
    enable = true;
    instances.default = {
      enable = true;
      configFile = config.sops.templates."easytier.toml".path;
    };
  };

  networking.firewall.allowedTCPPorts = lib.mkIf cfg.isBootstrap [peers.port];
  networking.firewall.allowedUDPPorts = [peers.port];

  networking.firewall.trustedInterfaces = [peers.interfaceName];
}
