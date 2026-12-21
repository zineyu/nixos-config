{inputs, ...}: {
  imports = [
    inputs.nixos-wsl.nixosModules.default
    ./wsl-config.nix
  ];
}
