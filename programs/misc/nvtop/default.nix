{pkgs, ...}: {
  config = {
    home.packages = [pkgs.nvtop];
  };
}
