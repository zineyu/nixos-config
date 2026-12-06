# 所有 NixOS host 无条件导入的模块树入口——广播-门控（broadcast-and-gate）的
# 广播侧。这里**不判断 host**：本地子树整棵扫进来，要不要生效由子树自己说。
# 有门控的子树在 default.nix 里读 specialArgs.host（server、desktop、platform）；
# 基线子树（common）与 hardware 不设 gate，条件在叶子模块体里。
#
# 新增子系统只需建目录 + default.nix，不必回来改这个文件。
#
# 显式列表只剩 modules/shared/ 的三片叶子：tailscale/ 与 mihomo/ 目录下并存 NixOS
# 与 Darwin 两份实现，选哪份由平台决定；sshd.nix 是单一跨平台文件，但位于扫描根
# 之外。两者都扫不出来。
{extraLibs, ...}: {
  imports =
    extraLibs.scanPaths ./.
    ++ [
      ../shared/sshd.nix
      ../shared/tailscale/nixos.nix
      ../shared/mihomo/nixos.nix
    ];
}
