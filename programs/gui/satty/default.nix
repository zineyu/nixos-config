{
  host,
  lib,
  pkgs,
  ...
}: {
  # 缺席轴：Wayland 截图标注工具，只在有图形会话的 Linux 机上存在。
  config = lib.mkIf (host.hasTag "gui" && host.platform.linux) {
    home.packages = [pkgs.satty];
  };
}
