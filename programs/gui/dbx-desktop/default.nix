{
  host,
  lib,
  pkgs,
  ...
}: {
  config = lib.mkIf (host.hasTag "gui") {
    home.packages = [(pkgs.callPackage ../../../pkgs/dbx-desktop/package.nix {})];
  };
}
