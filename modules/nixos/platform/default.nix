# 运行平台相关的 NixOS 模块。整棵子树按 platform 门控：`wsl.*` 选项由
# nixos-wsl 模块声明，非 WSL host 上连定义都不允许，因此不能逐文件 mkIf。
{
  extraLibs,
  host,
  lib,
  ...
}: {
  # lint-allow-imports-gate: platform/* 的选项由 nixos-wsl 模块声明，只能在
  # platform.wsl 的 host 上导入。
  imports = lib.optionals host.platform.wsl (extraLibs.scanPaths ./.);
}
