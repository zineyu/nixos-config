# 所有 nix-darwin host 无条件导入的模块树入口——Darwin 侧的广播。
#
# 本地模块整棵扫进来，每个文件自己读 specialArgs.host 决定是否生效（当前四个都
# 恒启用）。新增模块只需建文件 + 在头部写清生效条件，不必回来改这个文件。
#
# 显式列表只剩 modules/shared/ 的三片跨平台叶子：tailscale/ 与 mihomo/ 目录下并存
# NixOS 与 Darwin 两份实现，选哪份由平台决定；sshd.nix 是单一跨平台文件，但位于
# 扫描根之外。两者都扫不出来。
{extraLibs, ...}: {
  imports =
    extraLibs.scanPaths ./.
    ++ [
      ../shared/sshd.nix
      ../shared/tailscale/darwin.nix
      ../shared/mihomo/darwin.nix
    ];
}
