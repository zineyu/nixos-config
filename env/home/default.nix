# Home Manager 侧的基线入口。只有 base 在广播：每个 User Environment 都要它。
#
# 子系统（目前的 desktop）由 hosts/<hostname>/envs.nix 列出即启用，
# lib/mkSystem.nix 按名字取 env/<name>/home/default.nix。
{
  imports = [../base/home];
}
