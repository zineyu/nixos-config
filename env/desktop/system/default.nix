# 桌面的 NixOS 侧。列出即启用：只有把 "desktop" 写进 hosts/<hostname>/envs.nix
# 的主机导入这个文件。
#
# 桌面依赖同一组选项（音频、图形、门户、蓝牙等），所以这里的单位是整棵子树。
{
  imports = [
    ./audio.nix
    ./bluetooth.nix
    ./desktop.nix
    ./input-method.nix
    ./networking.nix
    ./stylix.nix
  ];
}
