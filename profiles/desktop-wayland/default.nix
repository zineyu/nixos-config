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
