{pkgs, ...}: {
  config = {
    home.packages = [pkgs.ast-grep];
  };
}
