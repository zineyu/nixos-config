# nixpkgs 里已经没有 android-udev-rules（上游认为 systemd 的 uaccess 规则覆盖了），
# 但 systemd 自带的 70-uaccess.rules 只认 MTP 的接口类（060101），不管 adb 用的
# FF4201，所以这里按厂商 ID 自己补。MODE 与上游 android-udev-rules 一致。
{...}: {
  config = {
    services.udev.extraRules = ''
      SUBSYSTEM=="usb", ATTR{idVendor}=="2717", MODE="0666"
      SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0666"
      SUBSYSTEM=="usb", ATTR{idVendor}=="05c6", MODE="0666"
    '';
  };
}
