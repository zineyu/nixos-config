# EasyTier 去中心化 P2P Mesh 虚拟网络（NixOS 侧）。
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

  # 公网引导节点放行 TCP+UDP 11010；普通节点放行 UDP 11010 有利于 NAT 打洞直连。
  networking.firewall.allowedTCPPorts = lib.mkIf cfg.isBootstrap [peers.port];
  networking.firewall.allowedUDPPorts = [peers.port];

  # EasyTier 成员间全互信，不进行节点隔离。
  networking.firewall.trustedInterfaces = [peers.interfaceName];
}
