{inputs, ...}: {
  nixpkgs.overlays = [(import ../../overlays/nixpaks.nix {inherit inputs;})];
}
