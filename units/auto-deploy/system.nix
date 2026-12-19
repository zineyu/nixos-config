{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.zine.services.autoDeploy;
  autoDeployScript = pkgs.writeShellApplication {
    name = "auto-deploy";
    runtimeInputs = [
      config.nix.package
      pkgs.coreutils
      pkgs.git
      pkgs.nixos-rebuild
    ];
    text = ''
      state_file="/var/lib/auto-deploy/rev"
      failed_file="/var/lib/auto-deploy/failed-rev"
      remote_rev=$(git ls-remote "${cfg.repoUrl}" "refs/heads/${cfg.branch}" | cut -f1)

      if [ -z "$remote_rev" ]; then
        echo "auto-deploy: failed to resolve ${cfg.branch} from ${cfg.repoUrl}" >&2
        exit 1
      fi

      local_rev=""
      if [ -f "$state_file" ]; then
        local_rev=$(cat "$state_file")
      fi

      if [ "$remote_rev" = "$local_rev" ]; then
        echo "auto-deploy: already at $remote_rev"
        exit 0
      fi

      # 同一失败修订不重复每 5 分钟重试，等远端推进新提交或人工清理 failed-rev 后再执行。
      if [ -f "$failed_file" ] && [ "$(cat "$failed_file")" = "$remote_rev" ]; then
        echo "auto-deploy: skipping previously failed rev $remote_rev (remove $failed_file to retry)"
        exit 0
      fi

      echo "auto-deploy: updating $local_rev -> $remote_rev (${cfg.branch})"
      if ! nixos-rebuild switch \
        --flake "${cfg.flakeRef}/${cfg.branch}#${config.networking.hostName}" \
        --refresh; then
        printf '%s\n' "$remote_rev" > "$failed_file"
        echo "auto-deploy: failed to switch to $remote_rev" >&2
        exit 1
      fi

      printf '%s\n' "$remote_rev" > "$state_file"
      rm -f "$failed_file"
      echo "auto-deploy: switched to $remote_rev"
    '';
  };
in {
  options.zine.services.autoDeploy = {
    repoUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://github.com/zineyu/nixos-config.git";
      description = "用于轮询目标分支 commit 的 Git 仓库地址。";
    };

    flakeRef = lib.mkOption {
      type = lib.types.str;
      default = "github:zineyu/nixos-config";
      description = "nixos-rebuild 使用的 flake 引用前缀（不含分支与主机名）。";
    };

    branch = lib.mkOption {
      type = lib.types.str;
      default = "ready";
      description = "CI 构建并推送缓存后推进的目标分支名。";
    };

    interval = lib.mkOption {
      type = lib.types.str;
      default = "5min";
      description = "轮询远端分支的时间间隔（systemd time span）。";
    };
  };

  config = {
    systemd.services.auto-deploy = {
      description = "Pull and activate NixOS configuration from ${cfg.branch} branch";
      wants = ["network-online.target"];
      after = ["network-online.target"];
      unitConfig.OnFailure = ["notify-gotify@%n.service"];
      # nixos-rebuild 需要系统工具链（systemd/mount 等）与 nix
      path = ["/run/current-system/sw"];
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = "15min";
        StateDirectory = "auto-deploy";
        ExecStart = lib.getExe autoDeployScript;
      };
    };

    systemd.timers.auto-deploy = {
      description = "Periodically check ${cfg.branch} branch for NixOS updates";
      wantedBy = ["timers.target"];
      timerConfig = {
        OnBootSec = "2min";
        OnUnitActiveSec = cfg.interval;
        RandomizedDelaySec = "30s";
        Persistent = true;
      };
    };
  };
}
