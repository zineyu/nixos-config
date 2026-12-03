{
  host,
  lib,
  pkgs,
  ...
}: {
  # 缺席轴：mpv 的桌面集成只在有图形会话的 Linux 机上成立。
  config = lib.mkIf (host.hasTag "gui" && host.platform.linux) {
    home.packages = [pkgs.mpv];

    xdg.mimeApps = {
      enable = true;

      defaultApplications = {
        "video/mp4" = lib.mkDefault "mpv.desktop";
        "video/x-matroska" = lib.mkDefault "mpv.desktop";
        "video/webm" = lib.mkDefault "mpv.desktop";
        "video/quicktime" = lib.mkDefault "mpv.desktop";
        "video/mpeg" = lib.mkDefault "mpv.desktop";
      };
      associations.added = {
        "video/mp4" = lib.mkDefault "mpv.desktop";
        "video/x-matroska" = lib.mkDefault "mpv.desktop";
        "video/webm" = lib.mkDefault "mpv.desktop";
        "video/quicktime" = lib.mkDefault "mpv.desktop";
        "video/mpeg" = lib.mkDefault "mpv.desktop";
      };
    };
  };
}
