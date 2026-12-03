{
  host,
  lib,
  pkgs,
  ...
}: {
  # 缺席轴：Wayland/X11 看图程序，macOS 用 Finder 的快速预览。
  config = lib.mkIf (host.hasTag "gui" && host.platform.linux) {
    home.packages = [pkgs.imv];

    xdg.mimeApps = {
      enable = true;

      defaultApplications = {
        "image/png" = lib.mkDefault "imv.desktop";
        "image/jpeg" = lib.mkDefault "imv.desktop";
        "image/gif" = lib.mkDefault "imv.desktop";
        "image/webp" = lib.mkDefault "imv.desktop";
        "image/bmp" = lib.mkDefault "imv.desktop";
        "image/tiff" = lib.mkDefault "imv.desktop";
      };
      associations.added = {
        "image/png" = lib.mkDefault "imv.desktop";
        "image/jpeg" = lib.mkDefault "imv.desktop";
        "image/gif" = lib.mkDefault "imv.desktop";
        "image/webp" = lib.mkDefault "imv.desktop";
        "image/bmp" = lib.mkDefault "imv.desktop";
        "image/tiff" = lib.mkDefault "imv.desktop";
      };
    };
  };
}
