{
  lib,
  pkgs,
  ...
}: {
  # KDE 文件管理器；macOS 用 Finder。
  config = {
    home.packages = [pkgs.kdePackages.dolphin];

    xdg.mimeApps = {
      enable = true;

      defaultApplications = {
        "inode/directory" = lib.mkDefault "org.kde.dolphin.desktop";
      };
      associations.added = {
        "inode/directory" = lib.mkDefault "org.kde.dolphin.desktop";
      };
    };
  };
}
