# nix-index-database 的 Darwin 侧：库与 comma 的接线同 NixOS
# （modules/nixos/common/nix-index.nix），由上游 darwinModules 提供。
# nix-darwin 的 programs.nix-index 只挂 `environment.interactiveShellInit`，
# 因此 macOS 的 zsh 里同样有 command-not-found 与 `,`。
{inputs, ...}: {
  imports = [inputs.nix-index-database.darwinModules.default];

  programs.nix-index-database.comma.enable = true;
}
