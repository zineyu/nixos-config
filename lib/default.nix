{lib}: {
  inherit (import ./scanPaths.nix {inherit lib;}) scanPaths;
  mimeDefaults = import ./mime-defaults.nix {inherit lib;};
}
