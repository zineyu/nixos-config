# Mihomo 订阅托管服务（仅限 EasyTier 内网访问）。
{
  config,
  lib,
  pkgs,
  ...
}: let
  port = 18080;
  peers = import ../../shared/easytier-peers.nix;
  python = pkgs.python3.withPackages (ps: [ps.pyyaml]);
  credentialsDir = "/run/credentials/mihomo-sub.service";
in {
  sops.secrets.mihomo_sub_proxies = {
    sopsFile = ../../../secrets/mihomo.yaml;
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
        "${../../shared/mihomo/config.yaml}"
        "--proxies-file"
        "${credentialsDir}/proxies.yaml"
        "--allowed-cidr"
        peers.cidr
        "--host"
        "0.0.0.0"
        "--port"
        (toString port)
      ];
      Restart = "on-failure";
      RestartSec = "5s";
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      NoNewPrivileges = true;
    };
  };
}
