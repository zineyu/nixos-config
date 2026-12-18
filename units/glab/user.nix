{pkgs, ...}: {
  config = {
    home.packages = [pkgs.glab];
  };
}
