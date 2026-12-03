# Host module for the `work-hp-laptop` machine (NixOS-WSL).
#
# WSL 的差异全部由 platform = "wsl" 承载（modules/nixos/platform/wsl.nix）。本机没有
# user 级覆盖，因此没有 ./home.nix。
{...}: {
  time.timeZone = "Asia/Shanghai";

  system.stateVersion = "26.05";
}
