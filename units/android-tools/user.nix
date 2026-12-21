{pkgs, ...}: {
  config = {
    home.packages = [pkgs.android-tools];
  };
}
