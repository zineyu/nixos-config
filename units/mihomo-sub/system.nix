# Mihomo 订阅托管服务（仅限 EasyTier 内网访问）。
#
# 复用 units/mihomo/config.yaml 与 sops 解密的 secrets/mihomo.yaml，启动时在内存中
# 拼装自包含订阅（/sub、/sub/mobile、/proxies.yaml），凭据经 LoadCredential 注入，
# 不进入 Nix store 也不落盘。端口不加入公网防火墙放行列表，仅通过 easytier0
# （trustedInterfaces）与应用层源 IP 白名单双层放行。
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.zine.services.mihomoSub;
  peers = import ../easytier/peers.nix;
  python = pkgs.python3.withPackages (ps: [ps.pyyaml]);
  credentialsDir = "/run/credentials/mihomo-sub.service";
in {
  options.zine.services.mihomoSub.port = lib.mkOption {
    type = lib.types.port;
    default = 18080;
    description = "EasyTier 内网订阅 HTTP 监听端口（不对外网防火墙放行）。";
  };

  config = {
    sops.secrets.mihomo_sub_proxies = {
      sopsFile = ../../secrets/mihomo.yaml;
      format = "yaml";
      key = "data";
      mode = "0400";
      restartUnits = ["mihomo-sub.service"];
    };

    systemd.services.mihomo-sub = {
      description = "Mihomo subscription HTTP service (EasyTier internal only)";
      wantedBy = ["multi-user.target"];
      after = [
        "network-online.target"
        "easytier-default.service"
      ];
      wants = ["network-online.target"];
      serviceConfig = {
        DynamicUser = true;
        LoadCredential = [
          "proxies.yaml:${config.sops.secrets.mihomo_sub_proxies.path}"
        ];
        ExecStart = lib.escapeShellArgs [
          (lib.getExe python)
          "${./server.py}"
          "--config-template"
          "${../mihomo/config.yaml}"
          "--proxies-file"
          "${credentialsDir}/proxies.yaml"
          "--allowed-cidr"
          peers.cidr
          "--host"
          "0.0.0.0"
          "--port"
          (toString cfg.port)
        ];
        Restart = "on-failure";
        RestartSec = "5s";
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        NoNewPrivileges = true;
      };
    };
  };
}
