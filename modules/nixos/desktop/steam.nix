{...}: {
  programs.steam = {
    enable = true;
    gamescopeSession.enable = true;
    # 桌面防火墙已在 desktop/networking.nix 中整体禁用，
    # 因此 remotePlay/dedicatedServer/localNetworkGameTransfers 的
    # openFirewall 选项不生效，此处不再重复开放端口。
  };

  # Steam 与多数游戏仍带 32 位二进制，需要 32 位图形驱动；enable32Bit 单独
  # 打开没有作用，因此这里连 enable 一起设置，不再依赖 nixos-generate-config
  # 生成的 hardware-configuration.nix 里那行。
  hardware.graphics.enable = true;
  hardware.graphics.enable32Bit = true;
}
