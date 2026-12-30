{
  buildGoModule,
  fetchFromGitHub,
  lib,
  pkgs,
}: let
  version = "0.1.0";
in
  buildGoModule {
    pname = "luogu-checkin";
    inherit version;

    src = fetchFromGitHub {
      owner = "zineyu";
      repo = "luogu_checkin";
      rev = "v${version}";
      hash = "sha256-7ACbdaKcMFH+qOxssQizQCjB2T+oPt5UKWXWbo12nd8=";
    };

    vendorHash = null;

    ldflags = ["-s" "-w" "-X main.version=${version}"];

    passthru.updateScript = import ../../lib/mkUpdateScript.nix pkgs {
      attr = "luogu-checkin";
    };

    meta = {
      description = "Luogu daily check-in with Gotify notifications";
      mainProgram = "luogu-checkin";
      platforms = lib.platforms.unix;
    };
  }
