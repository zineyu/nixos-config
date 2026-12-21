{
  inputs,
  pkgs,
  ...
}: let
  breezex-cursor = pkgs.callPackage ../../../units/breezex-cursor/package.nix {};
in {
  imports = [
    inputs.catppuccin.nixosModules.catppuccin
    inputs.stylix.nixosModules.stylix
  ];

  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "macchiato";
    accent = "blue";
    plymouth.enable = false;
  };

  stylix = {
    enable = true;
    autoEnable = true;
    enableReleaseChecks = false;
    polarity = "dark";
    base16Scheme = "${pkgs.base16-schemes}/share/themes/catppuccin-macchiato.yaml";

    cursor = {
      package = breezex-cursor;
      name = "BreezeX-Light";
      size = 24;
    };

    icons = {
      enable = true;
      package = pkgs.papirus-icon-theme;
      dark = "Papirus-Dark";
      light = "Papirus-Light";
    };

    fonts = {
      sansSerif = {
        package = pkgs.inter;
        name = "Inter";
      };
      serif = {
        package = pkgs.noto-fonts-cjk-serif;
        name = "Noto Serif CJK SC";
      };
      monospace = {
        package = pkgs.maple-mono.NF-CN;
        name = "Maple Mono NF CN";
      };
      emoji = {
        package = pkgs.noto-fonts-color-emoji;
        name = "Noto Color Emoji";
      };
    };

    targets = {
      grub.enable = false;
      plymouth.enable = false;
    };
  };
}
