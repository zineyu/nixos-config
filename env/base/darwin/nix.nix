let
  shared = import ../../../lib/nix-settings.nix;
in {
  nix.settings =
    shared
    // {
      trusted-users = ["zine"];
    };

  nix.gc = {
    automatic = true;
    options = "--delete-older-than 30d";
  };

  nixpkgs.config.allowUnfree = true;
}
