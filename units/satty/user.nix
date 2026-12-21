{pkgs, ...}: {
  config = {
    home.packages = [pkgs.satty];
  };
}
