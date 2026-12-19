# 服务端 systemd OnFailure 通用 Gotify 告警模板（notify-gotify@%n.service）。
#
# 凭据由 sops-nix 从主机 defaultSopsFile（secrets/aliyun-01.yaml）的
# `gotify_notify` 字段解密并通过 EnvironmentFile 注入：
#   GOTIFY_TOKEN=<app token>
#   GOTIFY_URL=http://127.0.0.1:1245   # 可选，默认直连本机 Gotify
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.zine.services.gotifyNotify;

  notifyScript = pkgs.writeShellApplication {
    name = "notify-gotify";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.systemd
    ];
    text = ''
      unit="''${1:-unknown}"

      if [ -z "''${GOTIFY_TOKEN:-}" ]; then
        echo "notify-gotify: GOTIFY_TOKEN is not set, cannot send alert for $unit" >&2
        exit 1
      fi

      gotify_url="''${GOTIFY_URL:-${cfg.defaultUrl}}"
      logs=$(journalctl -u "$unit" -n 20 --no-pager --output=short-iso 2>&1 || true)

      curl -fsS --max-time 15 -X POST "''${gotify_url%/}/message?token=$GOTIFY_TOKEN" \
        -F "title=[${config.networking.hostName}] 服务失败: $unit" \
        -F "message=$logs" \
        -F "priority=8" >/dev/null
    '';
  };
in {
  options.zine.services.gotifyNotify = {
    defaultUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:1245";
      description = "未在 gotify_notify secret 中显式覆盖 GOTIFY_URL 时使用的 Gotify 地址。";
    };
  };

  config = {
    sops.secrets.gotify_notify = {
      mode = "0400";
    };

    systemd.services."notify-gotify@" = {
      description = "Send Gotify alert for failed unit %i";
      after = ["network-online.target"];
      wants = ["network-online.target"];
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = "30s";
        EnvironmentFile = config.sops.secrets.gotify_notify.path;
        ExecStart = "${lib.getExe notifyScript} %i";
      };
    };
  };
}
