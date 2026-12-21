{pkgs, ...}: {
  config = {
    home.packages = [pkgs.tealdeer];
  };
}
