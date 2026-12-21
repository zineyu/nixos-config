{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.zine.services.backup;

  resticBackupScript = pkgs.writeShellApplication {
    name = "restic-s3-backup";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.restic
    ];
    text = ''
      paths=()
      for p in ${lib.escapeShellArgs cfg.paths}; do
        if [ -e "$p" ]; then
          paths+=("$p")
        fi
      done

      if [ "''${#paths[@]}" -eq 0 ]; then
        echo "restic-s3-backup: no existing paths to back up" >&2
        exit 0
      fi

      # 首次运行自动初始化仓库（退出码 10 表示仓库尚不存在，其他错误直接暴露）。
      status=0
      restic cat config --no-lock >/dev/null || status=$?
      if [ "$status" -eq 10 ]; then
        echo "restic-s3-backup: initializing restic repository"
        restic init
      elif [ "$status" -ne 0 ]; then
        exit "$status"
      fi

      restic backup \
        --host "${config.networking.hostName}" \
        --tag "automated" \
        "''${paths[@]}"

      restic forget \
        --host "${config.networking.hostName}" \
        --keep-daily 7 \
        --keep-weekly 4 \
        --keep-monthly 6 \
        --prune
    '';
  };
in {
  options.zine.services.backup = {
    paths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "/var/backup/postgresql"
        "/var/lib/vaultwarden"
      ];
      description = "需要纳入 restic 异地加密备份的本机路径列表。";
    };

    schedule = lib.mkOption {
      type = lib.types.str;
      default = "*-*-* 03:30:00";
      description = "restic 异地备份的 systemd OnCalendar 调度时间（晚于 03:00 的数据库导出）。";
    };
  };

  config = {
    environment.systemPackages = [pkgs.restic];

    sops.secrets.restic_s3 = {
      mode = "0400";
    };

    services.postgresqlBackup = {
      enable = true;
      backupAll = true;
      startAt = "*-*-* 03:00:00";
      compression = "gzip";
    };

    systemd.services.postgresqlBackup.unitConfig.OnFailure = [
      "notify-gotify@%n.service"
    ];

    systemd.services.restic-s3-backup = {
      description = "Encrypted restic backup of server state to S3-compatible storage";
      after = [
        "network-online.target"
        "postgresqlBackup.service"
      ];
      wants = ["network-online.target"];
      restartIfChanged = false;
      unitConfig.OnFailure = ["notify-gotify@%n.service"];
      environment.RESTIC_CACHE_DIR = "/var/cache/restic-s3-backup";
      serviceConfig = {
        Type = "oneshot";
        CacheDirectory = "restic-s3-backup";
        CacheDirectoryMode = "0700";
        EnvironmentFile = config.sops.secrets.restic_s3.path;
        TimeoutStartSec = "30min";
        ExecStart = lib.getExe resticBackupScript;
      };
    };

    systemd.timers.restic-s3-backup = {
      description = "Daily restic backup to S3-compatible storage";
      wantedBy = ["timers.target"];
      timerConfig = {
        OnCalendar = cfg.schedule;
        RandomizedDelaySec = "15min";
        Persistent = true;
      };
    };
  };
}
