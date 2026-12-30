pkgs: {
  attr,
  verifyCargoVendor ? false,
  generateLockfile ? false,
  extraArgs ? [],
}:
pkgs.writeShellApplication {
  name = "update-${attr}";
  runtimeInputs = [
    pkgs.nix-update
    pkgs.git
  ];
  text = let
    inherit (pkgs) lib;
    updateArgs = ["--flake"] ++ extraArgs ++ lib.optional generateLockfile "--generate-lockfile";
  in
    ''
      nix-update ${lib.escapeShellArgs updateArgs} ${lib.escapeShellArg attr} "$@"
    ''
    + lib.optionalString verifyCargoVendor ''
      nix build ".#${attr}.cargoDeps.vendorStaging" --no-link
    '';
}
