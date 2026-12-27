{
  inputs,
  pkgs,
  ...
}: let
  llmAgents = inputs.llm-agents-nix.packages.${pkgs.stdenv.hostPlatform.system};
  # WPS 自带 Qt 不认识桌面会话的 wayland 平台插件，也读不到系统全局之外的输入法配置；
  # 在入口脚本里固定走 XWayland 和 fcitx，避免 Wayland 会话下输入法失效。
  wps-office-cn = pkgs.wpsoffice-cn.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or []) ++ [pkgs.makeWrapper];
    postFixup =
      (old.postFixup or "")
      + ''
        for prog in wps wpp et wpspdf; do
          wrapProgram "$out/bin/$prog" \
            --set QT_QPA_PLATFORM xcb \
            --set QT_IM_MODULE fcitx \
            --set GTK_IM_MODULE fcitx \
            --set XMODIFIERS "@im=fcitx"
        done
      '';
  });
in {
  imports = [
    ./hardware.nix
    ../../profiles/base/nixos.nix
    ../../profiles/home/cli.nix
    ../../profiles/home/gui.nix
    ../../profiles/desktop-wayland
    ../../modules/system/aagl.nix
    ../../modules/system/android-tools.nix
    ../../modules/system/asusd.nix
    ../../modules/system/docker.nix
    ../../modules/system/easytier-nixos.nix
    ../../modules/system/kdeconnect.nix
    ../../modules/system/keyd.nix
    ../../modules/system/mihomo-nixos.nix
    ../../modules/system/nvidia.nix
    ../../modules/system/sshd-nixos.nix
    ../../modules/system/steam.nix
  ];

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
      (pkgs.callPackage ../../pkgs/plymouth-theme/package.nix {})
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

  # 双显卡（AMD APU + NVIDIA）PRIME offload 总线地址。
  hardware.nvidia.prime = {
    offload.enable = true;
    amdgpuBusId = "PCI:66:0:0";
    nvidiaBusId = "PCI:1:0:0";
  };

  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  home-manager.users.zine = {
    home.packages = [
      llmAgents.antigravity-cli
      llmAgents.antigravity-hub
      wps-office-cn
    ];

    # eDP 面板为 1.5 缩放：kitty 字号略小，hyprlock 字体按 1.5 倍放大。
    programs.kitty.font.size = 12.0;
    my.hyprlock.fontScale = 1.5;
  };

  # 首次安装时由 nixos-generate-config 写入，之后不要随 nixpkgs 更新而提升。
  system.stateVersion = "26.05";
}
