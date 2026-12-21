# 跨平台个人图形工作站应用（tianxuan / macbook-air-01 共享）。
{pkgs, ...}: let
  dbx-desktop = pkgs.callPackage ../../pkgs/dbx-desktop/package.nix {};
in {
  home-manager.users.zine = {
    imports = [
      ../../modules/home/kitty
      ../../modules/home/zed.nix
      ../../modules/home/zen-browser.nix
    ];

    programs.thunderbird.enable = true;
    programs.vscode.enable = true;

    home.packages = [
      pkgs.localsend
      dbx-desktop
    ];
  };
}
