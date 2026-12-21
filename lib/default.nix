{lib}: {
  inherit (import ./scanPaths.nix {inherit lib;}) scanPaths;
  inherit (import ./units.nix {}) unitModules;
  mimeDefaults = import ./mime-defaults.nix {inherit lib;};
}
