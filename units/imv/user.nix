{
  extraLibs,
  pkgs,
  ...
}: {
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
