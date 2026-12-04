# Host module for the `tianxuan` machine.
#
# 本文件只写这台机器的系统事实。模块树由 lib/mkSystem.nix 广播、由
# inventory.nix 的 tags 门控；user 级覆盖见 ./home.nix。
{pkgs, ...}: {
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];

  # Host-specific timezone.
  time.timeZone = "Asia/Shanghai";

  # System activation runs before /home is mounted, so keep the system copy
  # of the administrator age identity on the root filesystem.
  sops.age.keyFile = "/var/lib/sops-nix/key.txt";

  # 物理机使用最新 mainline 内核；WSL host 依赖 Windows 提供的内核，不设此项。
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # GRUB (EFI mode) is the boot loader for this host.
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
