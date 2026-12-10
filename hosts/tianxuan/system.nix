{pkgs, ...}: {
  imports = [
    ./hardware.nix
  ];

  time.timeZone = "Asia/Shanghai";

  # System activation runs before /home is mounted, so keep the system copy
  # of the administrator age identity on the root filesystem.
  sops.age.keyFile = "/var/lib/sops-nix/key.txt";

  boot.kernelPackages = pkgs.linuxPackages_latest;

  boot.consoleLogLevel = 3;
  boot.initrd.verbose = false;
  boot.kernelParams = [
    "quiet"
    "rd.udev.log_level=3"
    "rd.systemd.show_status=auto"
  ];

  boot.plymouth = {
    enable = true;
    theme = "catppuccin-macchiato";
    themePackages = [
      (pkgs.catppuccin-plymouth.override {variant = "macchiato";})
    ];
  };

  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    device = "nodev";
    configurationLimit = 20;
    theme = pkgs.catppuccin-grub.override {flavor = "macchiato";};
  };

  # Caps Lock 的 tap-hold 重映射由 units/kanata/system.nix 统一处理
  # （图层定义与 Darwin 侧共用 units/kanata/layers.kbd）。这里不再启用
  # keyd：两套实现会同时抓同一块键盘，实际生效的取决于启动顺序。

  # 首次安装时由 nixos-generate-config 写入，之后不要随 nixpkgs 更新而提升。
  system.stateVersion = "26.05";
}
