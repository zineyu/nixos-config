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
