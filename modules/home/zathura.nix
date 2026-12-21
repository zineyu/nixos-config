{
  extraLibs,
  pkgs,
  ...
}: {
  # zathura 是 X11/GTK 文档阅读器，没有图形会话的机器上用不到。
  config = {
    home.packages = [pkgs.zathura];

    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "org.pwmt.zathura.desktop";
      types = ["application/pdf"];
    };
  };
}
