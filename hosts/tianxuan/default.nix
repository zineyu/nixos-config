{pkgs, ...}: {
  imports = [
    ./hardware-configuration.nix
  ];

  time.timeZone = "Asia/Shanghai";

  # System activation runs before /home is mounted, so keep the system copy
  # of the administrator age identity on the root filesystem.
  sops.age.keyFile = "/var/lib/sops-nix/key.txt";

  boot.kernelPackages = pkgs.linuxPackages_latest;

  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    device = "nodev";
    configurationLimit = 20;
  };

  # Caps Lock 的 tap-hold 重映射由 modules/nixos/desktop/kanata.nix 统一处理
  # （图层定义与 Darwin 侧共用 modules/shared/kanata/layers.kbd）。这里不再启用
  # keyd：两套实现会同时抓同一块键盘，实际生效的取决于启动顺序。

  # 首次安装时由 nixos-generate-config 写入，之后不要随 nixpkgs 更新而提升。
  system.stateVersion = "26.05";
}
