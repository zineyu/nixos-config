{
  config,
  lib,
  pkgs,
  ...
}: let
  catppuccin-macchiato-tmTheme = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/catppuccin/bat/main/themes/Catppuccin%20Macchiato.tmTheme";
    name = "Catppuccin-macchiato.tmTheme";
    hash = "sha256-EQCQ9lW5cOVp2C+zeAwWF2m1m6I0wpDQA5wejEm7WgY=";
  };
in {
  config = {
    programs.yazi = {
      enable = true;
      theme = lib.mkIf (!(config.catppuccin.yazi.enable or false)) (import ./theme.nix {inherit lib;});
    };

    xdg.configFile."yazi/Catppuccin-macchiato.tmTheme" = lib.mkIf (!(config.catppuccin.yazi.enable or false)) {
      source = catppuccin-macchiato-tmTheme;
    };
  };
}
