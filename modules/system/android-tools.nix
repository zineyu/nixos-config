# Android 调试（udev USB 权限规则 + adb/fastboot CLI）。
{pkgs, ...}: {
  services.udev.extraRules = ''
    # Xiaomi
    SUBSYSTEM=="usb", ATTR{idVendor}=="2717", MODE="0666"
    # Google / Android 通用 adb、fastboot
    SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0666"
    # Qualcomm（fastboot、9008 刷机模式）
    SUBSYSTEM=="usb", ATTR{idVendor}=="05c6", MODE="0666"
  '';

  home-manager.sharedModules = [
    {home.packages = [pkgs.android-tools];}
  ];
}
