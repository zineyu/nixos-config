{pkgs, ...}: {
  fonts.packages = [pkgs.maple-mono.NF-CN];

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
