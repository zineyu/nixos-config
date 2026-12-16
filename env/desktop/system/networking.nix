{
  networking.networkmanager.enable = true;
  # 默认拒绝非信任网卡入站；tailscale0 由 units/tailscale/system.nix 加入 trustedInterfaces，
  # 局域网服务（kdeconnect / localsend / sunshine）在各自 unit 内按需放行端口。
  networking.firewall.enable = true;
}
