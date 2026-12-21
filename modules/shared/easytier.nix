# EasyTier 跨平台共享层（NixOS + nix-darwin）：
# - 网络凭据（secrets/easytier.yaml）与运行时 TOML 模板渲染；
# - 通过 home-manager.sharedModules 自动向用户环境注入 *.et.net SSH 别名
#   （无用户环境的服务器如 aliyun-01 上该列表惰性不生效）。
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.easytier;
  peers = import ./easytier-peers.nix;
  portStr = toString peers.port;
  isLinux = pkgs.stdenv.hostPlatform.isLinux;

  peerSection = lib.optionalString (!cfg.isBootstrap) ''

    [[peer]]
    uri = "tcp://${config.sops.placeholder.easytier_bootstrap_host}:${portStr}"

    [[peer]]
    uri = "udp://${config.sops.placeholder.easytier_bootstrap_host}:${portStr}"
  '';
in {
  options.my.easytier.isBootstrap = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      是否为公网引导/兜底中继节点（aliyun-01）。
      设为 true 时对外放行 TCP/UDP 11010 且不向自身拨号；设为 false 时向引导节点拨号。
    '';
  };

  config = {
    sops.secrets = let
      secretOpts = key:
        {
          sopsFile = ../../secrets/easytier.yaml;
          inherit key;
        }
        // lib.optionalAttrs isLinux {mode = "0400";};
    in {
      easytier_network_name = secretOpts "network_name";
      easytier_network_secret = secretOpts "network_secret";
      easytier_bootstrap_host = secretOpts "bootstrap_host";
    };

    sops.templates."easytier.toml" = {
      mode = "0400";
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
        ${lib.optionalString isLinux ''dev_name = "${peers.interfaceName}"''}
        accept_dns = true
      '';
    };

    # 启用 EasyTier 的主机自动获得 *.et.net MagicDNS SSH 别名；未启用 EasyTier 的
    # 主机（如 work-hp-laptop）天然不包含这些不可达别名。
    home-manager.sharedModules = [
      {
        programs.ssh.extraConfig = lib.mkAfter ''

          Host tianxuan
            HostName tianxuan.et.net
            User zine

          Host macbook-air-01
            HostName macbook-air-01.et.net
            User zine

          Host aliyun-01-et
            HostName aliyun-01.et.net
            User root

          Host tianxuan macbook-air-01 aliyun-01-et
            StrictHostKeyChecking accept-new
            # 弱网/休眠环境下及时探测连接死亡，避免终端挂死在假死连接上。
            ServerAliveInterval 30
            ServerAliveCountMax 3
        '';
      }
    ];
  };
}
