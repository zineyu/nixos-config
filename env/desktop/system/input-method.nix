{pkgs, ...}: let
  rime-flypy = pkgs.callPackage ../../../units/rime-flypy/package.nix {};
in {
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";

    fcitx5.waylandFrontend = true;
    fcitx5.addons = with pkgs; [
      fcitx5-rime
      rime-data
      rime-ice
      rime-flypy
      catppuccin-fcitx5
      qt6Packages.fcitx5-configtool
      kdePackages.fcitx5-qt
    ];
    fcitx5.settings.addons.classicui.globalSection = {
      Theme = "catppuccin-macchiato-blue";
      DarkTheme = "catppuccin-macchiato-blue";
      UseDarkTheme = "True";
      Font = "Inter 11";
      PerScreenDPI = "True";
    };
  };
}
