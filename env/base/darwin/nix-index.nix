{inputs, ...}: {
  imports = [inputs.nix-index-database.darwinModules.default];

  programs.nix-index-database.comma.enable = true;
}
