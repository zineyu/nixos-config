{pkgs, ...}: let
  sharedNixSettings = import ../../lib/nix-settings.nix;
in {
  system.primaryUser = "zine";

  users.knownUsers = ["zine"];

  users.users.zine = {
    name = "zine";
    uid = 501;
    home = "/Users/zine";
    shell = pkgs.fish;
  };

  nix.settings =
    sharedNixSettings
    // {
      trusted-users = ["zine"];
    };

  nixpkgs.config.allowUnfree = true;

  fonts.packages = [pkgs.maple-mono.NF-CN];

  # Let nix-darwin initialise its full environment before fish loads user
  # configuration. This includes the Home Manager per-user profile in PATH.
  programs.fish.enable = true;

  nix-homebrew = {
    enable = true;
    user = "zine";
  };

  homebrew = {
    enable = true;
    user = "zine";
    brews = [
      # mas is required by homebrew.masApps to install Mac App Store apps.
      "mas"
    ];
    casks = [
      "orbstack"
      "jordanbaird-ice"
    ];
    # Xcode is only distributed through the Mac App Store. Requires zine to
    # be signed in to the App Store app before activation.
    masApps = {
      Xcode = 497799835;
    };
    onActivation.cleanup = "none";
  };

  system.stateVersion = 6;
}
