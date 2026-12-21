# Linux Wayland 桌面整套配置（系统侧 SDDM/Umbriel/Noctalia/Stylix/音频/蓝牙/输入法 +
# 用户侧桌面会话、字体与 Linux 图形应用）。
{
  inputs,
  pkgs,
  ...
}: let
  nixpaks = import ../../pkgs/nixpaks {inherit inputs pkgs;};
in {
  imports = [
    ./system/audio.nix
    ./system/bluetooth.nix
    ./system/desktop.nix
    ./system/input-method.nix
    ./system/networking.nix
    ./system/stylix.nix
  ];

  # LocalSend 局域网发现与传输端口（应用本体由 profiles/home/gui.nix 安装）。
  networking.firewall = {
    allowedTCPPorts = [53317];
    allowedUDPPorts = [53317];
  };

  home-manager.users.zine = {
    imports = [
      ./home
      ../../modules/home/dolphin.nix
      ../../modules/home/imv.nix
      ../../modules/home/mpv.nix
      ../../modules/home/qbittorrent.nix
      ../../modules/home/zathura.nix
    ];

    home.packages = [
      pkgs.satty
      nixpaks.qq
      nixpaks.wechat
    ];
  };
}
