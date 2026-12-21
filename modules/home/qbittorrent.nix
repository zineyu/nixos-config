{
  extraLibs,
  pkgs,
  ...
}: {
  # Qt/KDE 下载器；macOS 上没有 .desktop 关联。
  config = {
    home.packages = [pkgs.qbittorrent];

    # 配置由 qBittorrent 自己在 ~/.config/qBittorrent/qBittorrent.conf 里维护
    # （运行时频繁改写，因此不做 home.file 软链，否则写只读的 store 会失败）。
    # 这里只接管磁力链接与 .torrent 文件的默认打开方式。
    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "org.qbittorrent.qBittorrent.desktop";
      types = [
        "x-scheme-handler/magnet"
        "application/x-bittorrent"
      ];
    };
  };
}
