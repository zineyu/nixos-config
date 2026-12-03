{
  host,
  lib,
  pkgs,
  ...
}: {
  # 缺席轴：zathura 是 X11/GTK 文档阅读器，没有图形会话的机器上无处挂载。
  config = lib.mkIf (host.hasTag "gui" && host.platform.linux) {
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
