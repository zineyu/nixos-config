{
  buildGoModule,
  fetchFromGitHub,
  lib,
  pkgs,
}: let
  version = "unstable-2025-12-18";
in
  buildGoModule {
    pname = "luogo-checkin";
    inherit version;

    src = fetchFromGitHub {
      owner = "zineyu";
      repo = "luogo_checkin";
      rev = "9f813a5105e1d90f66c297154bacfbf1ec4f569c";
      hash = "sha256-nfPpj2Yr5Z5L65zu6UWHY3ePSERiQsWv5LCMy2cvUYs=";
    };

    vendorHash = "sha256-9q451BDi0QCa0+YZLa3m2ITlWV/gCqQTf24qlqZnOFQ=";

    passthru.updateScript = import ../../lib/mkUpdateScript.nix pkgs {
      attr = "luogo-checkin";
      extraArgs = ["--version=unstable"];
    };

    meta = {
      description = "Automated Luogu daily check-in";
      mainProgram = "luogu_checkin";
      platforms = lib.platforms.unix;
    };
  }
