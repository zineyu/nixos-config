{
  extraLibs,
  pkgs,
  ...
}: {
  # Wayland/X11 看图程序；macOS 用 Finder 的快速预览。
  config = {
    home.packages = [pkgs.imv];

    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "imv.desktop";
      types = [
        "image/png"
        "image/jpeg"
        "image/gif"
        "image/webp"
        "image/bmp"
        "image/tiff"
      ];
    };
  };
}
