# Android 调试 CLI（adb / fastboot）；USB 权限规则在同目录 ./system.nix。
{pkgs, ...}: {
  config = {
    home.packages = [pkgs.android-tools];
  };
}
