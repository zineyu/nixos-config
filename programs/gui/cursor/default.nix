{
  host,
  lib,
  pkgs,
  ...
}: let
  breezex-cursor = pkgs.callPackage ../../../pkgs/breezex-cursor/package.nix {};
in {
  # XCursor 主题只对 Linux 图形会话有意义：macOS 的指针由系统管，Home Manager 的
  # home.pointerCursor 在 darwin 上直接断言失败。因此门控在 gui 标签（有没有图形
  # 会话）加 platform.nixos（用不用 Xcursor）上。
  config = lib.mkIf (host.hasTag "gui" && host.platform.nixos) {
    # pointerCursor 负责把主题链进 ~/.icons 并写 GTK/Xcursor 设置；包本身也进
    # home.packages，供按名字从 Xcursor 路径查找主题的应用使用。
    home.packages = [breezex-cursor];

    home.pointerCursor = {
      enable = true;
      name = "BreezeX-Light";
      package = breezex-cursor;
      size = 24;
      x11.enable = true;
      gtk.enable = true;
    };
  };
}
