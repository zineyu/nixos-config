# Luogu 每日签到工具。
#
# package.nix 放在 pkgs/ 下才会被 flake 暴露为 `.#luogu-checkin`，
# `checks.update-scripts` 从 flake 派生更新清单，nix-update 才能升级它。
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
