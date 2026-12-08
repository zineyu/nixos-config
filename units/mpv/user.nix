{
  extraLibs,
  pkgs,
  ...
}: {
  # mpv 的桌面集成只在有图形会话的 Linux 机上成立。
  config = {
    home.packages = [pkgs.mpv];

    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "mpv.desktop";
      types = [
        "video/mp4"
        "video/x-matroska"
        "video/webm"
        "video/quicktime"
        "video/mpeg"
      ];
    };
  };
}
