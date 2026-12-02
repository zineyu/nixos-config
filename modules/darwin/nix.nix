{
  # Darwin 侧的 nix 守护进程设置。与 modules/nixos/common/nix.nix 对称：
  # 那条每周 GC 在 NixOS 上由 systemd timer 跑，Darwin 之前没有任何 GC，
  # macbook-air-01 的 store 只增不减。
  #
  # nix-darwin 用 launchd 的 StartCalendarInterval 而不是 NixOS 的 `dates`，
  # 默认每周日 03:15。
  nix.gc = {
    automatic = true;
    options = "--delete-older-than 30d";
  };
}
