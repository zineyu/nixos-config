{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.notify;

  notifyScript = pkgs.writeShellApplication {
    name = "notify-gotify";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.systemd
    ];
    text = ''
      unit="''${1:-unknown}"
      cred_file="''${CREDENTIALS_DIRECTORY:-}/gotify_notify"

      if [ ! -r "$cred_file" ]; then
        echo "notify-gotify: credential file is not readable at $cred_file" >&2
        exit 1
      fi

      gotify_token=""
      gotify_url="${cfg.gotifyUrl}"
      while IFS= read -r line || [ -n "$line" ]; do
        line="''${line%$'\r'}"
        case "$line" in
          ""|"#"*) continue ;;
          GOTIFY_TOKEN=*) gotify_token="''${line#GOTIFY_TOKEN=}" ;;
          GOTIFY_URL=*) gotify_url="''${line#GOTIFY_URL=}" ;;
        esac
      done < "$cred_file"

      strip_quotes() {
        local v="$1"
        if [ "''${#v}" -ge 2 ]; then
          case "$v" in
            \"*\") v="''${v#\"}"; v="''${v%\"}" ;;
            \'*\') v="''${v#\'}"; v="''${v%\'}" ;;
          esac
        fi
        printf '%s' "$v"
      }

      gotify_token=$(strip_quotes "$gotify_token")
      gotify_url=$(strip_quotes "$gotify_url")

      if [ -z "$gotify_token" ]; then
        echo "notify-gotify: GOTIFY_TOKEN is not set, cannot send alert for $unit" >&2
        exit 1
      fi

      escaped_token=''${gotify_token//\\/\\\\}
      escaped_token=''${escaped_token//\"/\\\"}
      logs=$(journalctl -u "$unit" -n 20 --no-pager --output=short-iso 2>&1 || true)

      printf 'header = "X-Gotify-Key: %s"\n' "$escaped_token" \
        | curl -fsS --max-time 15 -K - -X POST "''${gotify_url%/}/message" \
          -F "title=[${config.networking.hostName}] 服务失败: $unit" \
          -F "message=$logs" \
          -F "priority=8" >/dev/null
    '';
  };
in {
  options.my.notify.gotifyUrl = lib.mkOption {
    type = lib.types.str;
    default = "http://127.0.0.1:1245";
    description = "未在 gotify_notify secret 中显式覆盖 GOTIFY_URL 时使用的 Gotify 地址。";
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
        DynamicUser = true;
        SupplementaryGroups = ["systemd-journal"];
        LoadCredential = [
          "gotify_notify:${config.sops.secrets.gotify_notify.path}"
        ];
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        ExecStart = "${lib.getExe notifyScript} %i";
      };
    };
  };
}
