{pkgs, ...}: {
  time.timeZone = "Asia/Shanghai";

  # System activation runs before /home is mounted, so keep the system copy
  # of the administrator age identity on the root filesystem.
  sops.age.keyFile = "/var/lib/sops-nix/key.txt";

  boot.kernelPackages = pkgs.linuxPackages_latest;

  boot.consoleLogLevel = 3;
  boot.kernelParams = [
    "quiet"
    "splash"
    "rd.udev.log_level=3"
    "rd.systemd.show_status=auto"
  ];

  boot.plymouth = {
    enable = true;
    theme = "nixos-macchiato";
    themePackages = [
      (pkgs.callPackage ../../units/plymouth-theme/package.nix {})
    ];
  };

  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    device = "nodev";
    configurationLimit = 20;
    gfxmodeEfi = "1280x720,1920x1080,auto";
  };

  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  system.stateVersion = "26.05";
}
