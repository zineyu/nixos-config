{pkgs, ...}: {
  config = {
    home.packages = [pkgs.jless];
  };
}
