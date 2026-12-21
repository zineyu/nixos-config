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
