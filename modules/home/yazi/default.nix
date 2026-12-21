{
  config,
  lib,
  pkgs,
  ...
}: let
  # Catppuccin Macchiato syntax theme for yazi previews, referenced by
  # syntect_theme in theme.nix. Source: catppuccin/bat.
  catppuccin-macchiato-tmTheme = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/catppuccin/bat/main/themes/Catppuccin%20Macchiato.tmTheme";
    name = "Catppuccin-macchiato.tmTheme";
    hash = "sha256-EQCQ9lW5cOVp2C+zeAwWF2m1m6I0wpDQA5wejEm7WgY=";
  };
in {
  config = {
    # settings 和 keymap 不再写：yazi 自己是唯一来源，抄进来的默认值只会随
    # nixpkgs 升级变成过期快照。只有 theme 里那一项 syntect_theme 是自己加的。
    programs.yazi = {
      enable = true;
      theme = lib.mkIf (!(config.catppuccin.yazi.enable or false)) (import ./theme.nix {inherit lib;});
    };

    xdg.configFile."yazi/Catppuccin-macchiato.tmTheme" = lib.mkIf (!(config.catppuccin.yazi.enable or false)) {
      source = catppuccin-macchiato-tmTheme;
    };
  };
}
