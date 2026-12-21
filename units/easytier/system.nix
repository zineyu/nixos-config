{
  config,
  lib,
  ...
}: let
  cfg = config.zine.services.easytier;
  peers = import ./peers.nix;
  portStr = toString peers.port;
  iface = peers.interfaceName;

  peerSection = lib.optionalString (!cfg.isBootstrap) ''

    [[peer]]
    uri = "tcp://${config.sops.placeholder.easytier_bootstrap_host}:${portStr}"

    [[peer]]
    uri = "udp://${config.sops.placeholder.easytier_bootstrap_host}:${portStr}"
  '';
in {
  options.zine.services.easytier.isBootstrap = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      是否为公网引导/兜底中继节点（aliyun-01）。
      设为 true 时对外放行 TCP/UDP 11010 且不向自身拨号；设为 false 时向引导节点拨号。
    '';
  };

  config = {
    sops.secrets = {
      easytier_network_name = {
        sopsFile = ../../secrets/easytier.yaml;
        key = "network_name";
        mode = "0400";
      };
      easytier_network_secret = {
        sopsFile = ../../secrets/easytier.yaml;
        key = "network_secret";
        mode = "0400";
      };
      easytier_bootstrap_host = {
        sopsFile = ../../secrets/easytier.yaml;
        key = "bootstrap_host";
        mode = "0400";
      };
    };

    sops.templates."easytier.toml" = {
      mode = "0400";
      restartUnits = ["easytier-default.service"];
      content = ''
        instance_name = "default"
        hostname = "${config.networking.hostName}"
        dhcp = true
        listeners = [
          "tcp://0.0.0.0:${portStr}",
          "udp://0.0.0.0:${portStr}",
        ]

        [network_identity]
        network_name = "${config.sops.placeholder.easytier_network_name}"
        network_secret = "${config.sops.placeholder.easytier_network_secret}"
        ${peerSection}
        [flags]
        dev_name = "${iface}"
        accept_dns = true
      '';
    };

    services.easytier = {
      enable = true;
      instances.default = {
        enable = true;
        configFile = config.sops.templates."easytier.toml".path;
      };
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.isBootstrap [peers.port];
    networking.firewall.allowedUDPPorts = [peers.port];

    networking.firewall.trustedInterfaces = [iface];
  };
}
