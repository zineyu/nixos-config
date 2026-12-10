# 桌面外观统一：GTK 主题、Papirus 图标、全局光标与暗色偏好。
#
# 由 env/desktop/home/default.nix 的 scanPaths 自动导入。
{pkgs, ...}: let
  breezex-cursor = pkgs.callPackage ../../../units/breezex-cursor/package.nix {};
in {
  home.pointerCursor = {
    package = breezex-cursor;
    name = "BreezeX-Light";
    size = 24;
    gtk.enable = true;
    x11.enable = true;
  };

  gtk = {
    enable = true;

    theme = {
      package = pkgs.adw-gtk3;
      name = "adw-gtk3-dark";
    };

    iconTheme = {
      package = pkgs.papirus-icon-theme;
      name = "Papirus-Dark";
    };

    font = {
      name = "Inter";
      size = 10;
    };

    gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
    gtk4.extraConfig.gtk-application-prefer-dark-theme = 1;
  };

  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
  };
}
