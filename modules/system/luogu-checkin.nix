{
  config,
  lib,
  pkgs,
  ...
}: let
  pkg = pkgs.callPackage ../../pkgs/luogu-checkin/package.nix {};
in {
  sops.secrets.luogu_checkin = {
    sopsFile = ../../secrets/luogu-checkin.yaml;
    owner = "luogu-checkin";
    group = "luogu-checkin";
    mode = "0400";
  };

  users.users.luogu-checkin = {
    isSystemUser = true;
    group = "luogu-checkin";
    description = "Luogu check-in service user";
  };

  users.groups.luogu-checkin = {};

  systemd.services.luogu-checkin = {
    description = "Luogu daily check-in";
    after = ["network-online.target"];
    wants = ["network-online.target"];
    unitConfig.OnFailure = ["notify-gotify@%n.service"];
    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "2min";
      ExecStart = lib.getExe pkg;
      EnvironmentFile = config.sops.secrets.luogu_checkin.path;
      User = "luogu-checkin";
      Group = "luogu-checkin";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
    };
  };

  systemd.timers.luogu-checkin = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "*-*-* 08:00:00 Asia/Shanghai";
      Persistent = true;
      Unit = "luogu-checkin.service";
    };
  };
}
