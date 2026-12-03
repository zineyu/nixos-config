{pkgs, ...}: {
  config = {
    home.packages = [pkgs.glow];
  };
}
