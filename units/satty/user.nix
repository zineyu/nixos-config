{pkgs, ...}: {
  # Wayland 截图标注工具，只在有图形会话的 Linux 机上有意义。
  config = {
    home.packages = [pkgs.satty];
  };
}
