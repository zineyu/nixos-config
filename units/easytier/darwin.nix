{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.zine.services.easytier;
  peers = import ./peers.nix;
  portStr = toString peers.port;
  configPath = config.sops.templates."easytier.toml".path;

  launcher = pkgs.writeShellScript "easytier-launcher" ''
    set -eu

    while ! {
      [ -r "${configPath}" ] \
        && /sbin/route -n get default >/dev/null 2>&1
    }; do
      /bin/sleep 5
    done

    exec ${pkgs.easytier}/bin/easytier-core -c "${configPath}"
  '';
in {
  options.zine.services.easytier.isBootstrap = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "是否为公网引导/兜底中继节点（Darwin 主机通常为 false）。";
  };

  config = {
    environment.systemPackages = [pkgs.easytier];

    sops.secrets = {
      easytier_network_name = {
        sopsFile = ../../secrets/easytier.yaml;
        key = "network_name";
      };
      easytier_network_secret = {
        sopsFile = ../../secrets/easytier.yaml;
        key = "network_secret";
      };
      easytier_bootstrap_host = {
        sopsFile = ../../secrets/easytier.yaml;
        key = "bootstrap_host";
      };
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
        ${lib.optionalString (!cfg.isBootstrap) ''

          [[peer]]
          uri = "tcp://${config.sops.placeholder.easytier_bootstrap_host}:${portStr}"

          [[peer]]
          uri = "udp://${config.sops.placeholder.easytier_bootstrap_host}:${portStr}"
        ''}
        [flags]
        accept_dns = true
      '';
    };

    # 可执行文件必须经 `command` 交付，不能直接写 `serviceConfig.ProgramArguments`：
    # nix-darwin 只对 `command` 注入 `/bin/wait4path /nix/store` 包装，
    # 避免开机早于 /nix 卷挂载完成时启动失败（同 units/mihomo/darwin.nix）。
    launchd.daemons.easytier = {
      command = "${launcher}";
      serviceConfig = {
        KeepAlive = true;
        RunAtLoad = true;
        ThrottleInterval = 30;
        ProcessType = "Background";
        StandardOutPath = "/var/log/easytier.log";
        StandardErrorPath = "/var/log/easytier.log";
      };
    };
  };
}
