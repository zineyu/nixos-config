# nix-darwin 主机通用基线。
{
  inputs,
  pkgs,
  ...
}: let
  sharedNix = import ../../lib/nix-settings.nix;
in {
  imports = [
    inputs.nix-homebrew.darwinModules.nix-homebrew
    inputs.sops-nix.darwinModules.sops
    inputs.home-manager.darwinModules.home-manager
    inputs.nix-index-database.darwinModules.default
    ./home-manager.nix
  ];

  nix.settings =
    sharedNix
    // {
      trusted-users = ["zine"];
    };

  nix.gc = {
    automatic = true;
    options = "--delete-older-than 30d";
  };

  nixpkgs.config.allowUnfree = true;

  # TODO: nixpkgs 修复 zig 0.16 在 Darwin 上的构建后移除此覆盖。
  # nixpkgs 给 zig 0.16 配了 Clang 23，把 uintptr_t* 传给 uint64_t* 报错，stage1 编译失败。
  nixpkgs.overlays = [
    (_final: prev: {
      zig_0_16 = prev.zig_0_16.overrideAttrs (old: {
        NIX_CFLAGS_COMPILE =
          (old.NIX_CFLAGS_COMPILE or "")
          + " -Wno-error=incompatible-pointer-types";
      });
    })
  ];

  programs.nix-index-database.comma.enable = true;

  system.primaryUser = "zine";
  users.knownUsers = ["zine"];
  users.users.zine = {
    name = "zine";
    uid = 501;
    home = "/Users/zine";
    shell = pkgs.fish;
  };

  programs.fish.enable = true;
}
