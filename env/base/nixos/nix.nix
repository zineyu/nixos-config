let
  shared = import ../../../lib/nix-settings.nix;
in {
  nix.settings =
    shared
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
}
