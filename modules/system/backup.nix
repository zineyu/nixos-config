# 服务器数据备份：
# 1. 本机 PostgreSQL 每日逻辑全量导出（/var/backup/postgresql/all.sql.gz）。
# 2. Restic 异地加密备份至 S3 兼容存储，路径由各服务通过 my.backup.paths 自行注册。
#
# 凭据由 sops-nix 从主机 defaultSopsFile 的 `restic_s3` 字段解密并通过 EnvironmentFile 注入。
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.backup;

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
  options.my.backup.paths = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [];
    description = "需要纳入 restic 异地加密备份的本机路径列表（由各服务模块自行追加）。";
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

    my.backup.paths = ["/var/backup/postgresql"];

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
        OnCalendar = "*-*-* 03:30:00";
        RandomizedDelaySec = "15min";
        Persistent = true;
      };
    };
  };
}
