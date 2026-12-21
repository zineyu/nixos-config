{
  extraLibs,
  pkgs,
  ...
}: {
  config = {
    home.packages = [pkgs.qbittorrent];

    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "org.qbittorrent.qBittorrent.desktop";
      types = [
        "x-scheme-handler/magnet"
        "application/x-bittorrent"
      ];
    };
  };
}
