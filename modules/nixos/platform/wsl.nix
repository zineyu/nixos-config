# NixOS-WSL：复用 Windows 提供的内核，因此没有任何 boot.kernelPackages 设置。
#
# 只在 modules/nixos/platform/default.nix 命中 platform = "wsl" 时导入。`wsl.*`
# 选项由 nixos-wsl 模块声明，所以设置（wsl-config.nix）必须与该模块一起导入：
# 在非 WSL host 上无条件定义 `wsl.*`，哪怕包在 lib.mkIf false 里，module system
# 也会因 option 不存在而在求值期报错。
{inputs, ...}: {
  imports = [
    inputs.nixos-wsl.nixosModules.default
    ./wsl-config.nix
  ];
}
