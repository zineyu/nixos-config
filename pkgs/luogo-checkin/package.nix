# Luogu 每日签到工具。
#
# 从 modules/nixos/server/luogo_checkin.nix 的内联定义迁出：配方放在 pkgs/ 下才会
# 被 flake 暴露为 `.#luogo-checkin`，`checks.update-scripts` 从 flake 派生更新清单，
# nix-update 才能升级它（内联在模块里的定义永远不会被 CI 更新）。
#
# 上游不打 tag，版本号由提交日期推导，因此 updateScript 需要 `--version=unstable`。
{
  buildGoModule,
  fetchFromGitHub,
  git,
  lib,
  nix-update,
  writeShellApplication,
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

    passthru.updateScript =
      import ../../lib/mkUpdateScript.nix
      {
        inherit writeShellApplication nix-update git lib;
      }
      {
        name = "update-luogo-checkin";
        attr = "luogo-checkin";
        extraArgs = ["--version=unstable"];
      };

    meta = {
      description = "Automated Luogu daily check-in";
      mainProgram = "luogu_checkin";
      platforms = lib.platforms.unix;
    };
  }
