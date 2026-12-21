{
  extraLibs,
  pkgs,
  ...
}: {
  imports = extraLibs.scanPaths ./.;

  environment.systemPackages = [pkgs.dix];
}
