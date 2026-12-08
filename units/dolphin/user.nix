{
  extraLibs,
  pkgs,
  ...
}: {
  # KDE 文件管理器；macOS 用 Finder。
  config = {
    home.packages = [pkgs.kdePackages.dolphin];

    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "org.kde.dolphin.desktop";
      types = ["inode/directory"];
    };
  };
}
