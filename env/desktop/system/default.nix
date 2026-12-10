# 桌面的 NixOS 侧。列出即启用：只有把 "desktop" 写进 hosts/<hostname>/envs.nix
# 的主机导入这个文件。
#
# 整棵显式列出而不是扫描：aagl 的断言与 option 无法在模块体内逐个关闭，桌面又依赖
# 同一组选项（音频、图形、门户），所以这里的单位是整棵子树。
{inputs, ...}: {
  imports = [
    inputs.aagl.nixosModules.default

    ./audio.nix
    ./bluetooth.nix
    ./desktop.nix
    ./input-method.nix
    ./networking.nix
    ./nixpak.nix
    ./packages.nix
    ./steam.nix
    ./stylix.nix
  ];
}
