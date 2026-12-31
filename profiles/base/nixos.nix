# NixOS 主机通用基线。
{
  inputs,
  pkgs,
  vars,
  ...
}: let
  sharedNix = import ../../lib/nix-settings.nix;
in {
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.sops-nix.nixosModules.sops
    inputs.nix-index-database.nixosModules.default
    ./home-manager.nix
  ];

  nix.settings =
    sharedNix
    // {
      trusted-users = ["zine"];
      auto-optimise-store = true;
    };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  services.journald.settings.Journal = {
    SystemMaxUse = "1G";
  };

  nixpkgs.config.allowUnfree = true;

  i18n.defaultLocale = "zh_CN.UTF-8";

  programs.nix-index-database.comma.enable = true;
  programs.fish.enable = true;

  environment.systemPackages = with pkgs; [
    vim
    wget
  ];

  users.users.zine = {
    isNormalUser = true;
    extraGroups = ["wheel"];
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [vars.ssh.personalPublicKey];
  };
}
