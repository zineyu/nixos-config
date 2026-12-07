{
  lib,
  pkgs,
  ...
}: {
  # zathura 是 X11/GTK 文档阅读器，没有图形会话的机器上用不到。
  config = {
    home.packages = [pkgs.zathura];

    xdg.mimeApps = {
      enable = true;

      defaultApplications = {
        "application/pdf" = lib.mkDefault "org.pwmt.zathura.desktop";
      };
      associations.added = {
        "application/pdf" = lib.mkDefault "org.pwmt.zathura.desktop";
      };
    };
  };
}
