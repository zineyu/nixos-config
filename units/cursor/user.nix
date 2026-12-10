{
  lib,
  pkgs,
  ...
}: let
  breezex-cursor = pkgs.callPackage ../breezex-cursor/package.nix {};
in {
  # XCursor 主题只对 Linux 图形会话有意义：macOS 的指针由系统管，Home Manager 的
  # home.pointerCursor 在 darwin 上直接断言失败，所以 macbook 的 units.nix 不列它。
  config = {
    # pointerCursor 负责把主题链进 ~/.icons 并写 GTK/Xcursor 设置；包本身也进
    # home.packages，供按名字从 Xcursor 路径查找主题的应用使用。
    home.packages = [breezex-cursor];

    home.pointerCursor = {
      enable = lib.mkDefault true;
      name = lib.mkDefault "BreezeX-Light";
      package = lib.mkDefault breezex-cursor;
      size = lib.mkDefault 24;
      x11.enable = lib.mkDefault true;
      gtk.enable = lib.mkDefault true;
    };
  };
}
