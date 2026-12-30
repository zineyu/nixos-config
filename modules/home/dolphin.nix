{
  extraLibs,
  pkgs,
  ...
}: {
  config = {
    home.packages = [pkgs.kdePackages.dolphin];

    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "org.kde.dolphin.desktop";
      types = ["inode/directory"];
    };
  };
}
