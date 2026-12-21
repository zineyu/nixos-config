{pkgs, ...}: {
  config = {
    home.packages = [pkgs.mihomo];
  };
}
