{
  config,
  lib,
  pkgs,
  ...
}: let
  pkg = pkgs.callPackage ../../pkgs/luogo-checkin/package.nix {};
in {
  sops.secrets.luogo_checkin = {
    owner = "luogo_checkin";
    group = "luogo_checkin";
    mode = "0400";
  };

  users.users.luogo_checkin = {
    isSystemUser = true;
    group = "luogo_checkin";
    home = "/var/lib/luogo_checkin";
    createHome = true;
    description = "Luogu check-in service user";
  };

  users.groups.luogo_checkin = {};

  systemd.services.luogo_checkin = {
    description = "Luogu daily check-in";
    unitConfig.OnFailure = ["notify-gotify@%n.service"];
    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "2min";
      ExecStart = lib.getExe pkg;
      EnvironmentFile = config.sops.secrets.luogo_checkin.path;
      User = "luogo_checkin";
      Group = "luogo_checkin";
    };
  };

  systemd.timers.luogo_checkin = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "*-*-* 08:00:00 Asia/Shanghai";
      Persistent = true;
      Unit = "luogo_checkin.service";
    };
  };
}
