# NixOS 侧的基线入口。只有 base 在广播：每台 NixOS 主机都要它。
#
# 子系统（desktop、server、wsl）不在这里，由各自的 hosts/<hostname>/envs.nix
# 列出即启用，lib/mkSystem.nix 按名字取 env/<name>/system/default.nix。
{
  imports = [../base/nixos];
}
