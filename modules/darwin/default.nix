# 所有 nix-darwin host 无条件导入的模块树入口——Darwin 侧的广播。
#
#   子树                           生效条件
#   ./nix.nix                      无条件（Darwin 侧的 nix 守护进程设置，含每周 GC）
#   ./nix-index.nix                无条件（预构建 nix-index 库、command-not-found 与 comma）
#   ./sops.nix                     无条件（Darwin 的 secret 基座，programs 依赖其 age identity）
#   ./kanata.nix                   无条件（键盘重映射，图层与 NixOS 侧共用）
#   ../shared/sshd.nix             host.profile.personal（跨平台叶子，自行门控）
#   ../shared/tailscale/darwin.nix host.profile.personal（跨平台叶子，自行门控）
#   ../shared/mihomo/darwin.nix    host.platform.darwin（跨平台叶子，自行门控）
{...}: {
  imports = [
    ./nix.nix
    ./nix-index.nix
    ./sops.nix
    ./kanata.nix
    ../shared/sshd.nix
    ../shared/tailscale/darwin.nix
    ../shared/mihomo/darwin.nix
  ];
}
