# nix-darwin 的 programs.nix-index 只挂 `environment.interactiveShellInit`，
# 因此 macOS 的 zsh 里同样有 command-not-found 与 `,`。
{inputs, ...}: {
  imports = [inputs.nix-index-database.darwinModules.default];

  programs.nix-index-database.comma.enable = true;
}
