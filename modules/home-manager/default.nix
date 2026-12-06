# Home Manager 模块树入口：common（基线）与 desktop（用户级桌面层）。
# 由 lib/mkSystem.nix 无条件接入每个 User Environment 的 sharedModules。
{extraLibs, ...}: {
  imports = extraLibs.scanPaths ./.;
}
