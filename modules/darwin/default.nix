# Darwin 侧的广播；显式列表的理由见 modules/nixos/default.nix。
{extraLibs, ...}: {
  imports =
    extraLibs.scanPaths ./.
    ++ [
      ../shared/sshd.nix
      ../shared/tailscale/darwin.nix
      ../shared/mihomo/darwin.nix
    ];
}
