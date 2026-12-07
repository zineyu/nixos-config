# WSL 子系统。列出即启用：只有把 "wsl" 写进 hosts/<hostname>/envs.nix 的主机
# 导入这个文件。`wsl.*` 选项由 nixos-wsl 模块声明，非 WSL 主机上连定义都不允许，
# 所以它不能和 NixOS 基线放在一起。
{extraLibs, ...}: {
  imports = extraLibs.scanPaths ./.;
}
