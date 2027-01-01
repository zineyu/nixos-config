{
  lib,
  pkgs,
  ...
}: let
  umbriel = lib.getExe pkgs.umbriel;

  lockSession = pkgs.writeShellApplication {
    name = "swayidle-lock-session";
    runtimeInputs = [
      pkgs.hyprlock
      pkgs.procps
    ];
    text = ''
      if pidof hyprlock >/dev/null 2>&1; then
        exit 0
      fi
      # swayidle 默认启用 -w，必须让 hyprlock 后台运行，避免阻塞事件循环导致后续超时（如息屏）失效。
      hyprlock "$@" </dev/null >/dev/null 2>&1 &
    '';
  };

  lockIfIdle = pkgs.writeShellApplication {
    name = "swayidle-lock-if-idle";
    runtimeInputs = [
      pkgs.gnugrep
      pkgs.playerctl
      pkgs.systemd
    ];
    text = ''
      if playerctl -a status 2>/dev/null | grep -qx Playing; then
        exit 0
      fi
      exec loginctl lock-session
    '';
  };

  beforeSleep = pkgs.writeShellApplication {
    name = "swayidle-before-sleep";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.procps
    ];
    text = ''
      if pidof hyprlock >/dev/null 2>&1; then
        exit 0
      fi
      # swayidle -w 在 before-sleep 期间单线程阻塞，不能只发 loginctl lock-session 等自己再处理 Lock 信号；
      # 直接拉起 hyprlock 并短暂等待锁屏接管，确保系统挂起前已完成锁屏。
      ${lib.getExe lockSession} --immediate-render --no-fade-in
      sleep 0.5
    '';
  };
in {
  services.swayidle = {
    enable = true;
    systemdTargets = ["umbriel-session.target"];

    events = {
      lock = lib.getExe lockSession;
      before-sleep = lib.getExe beforeSleep;
      after-resume = "${umbriel} msg dpms-on";
    };

    timeouts = [
      {
        timeout = 300;
        command = lib.getExe lockIfIdle;
      }
      {
        timeout = 600;
        command = "${umbriel} msg dpms-off";
        resumeCommand = "${umbriel} msg dpms-on";
      }
    ];
  };
}
