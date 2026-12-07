{pkgs, ...}: {
  config = {
    home.packages = [pkgs.localsend];
  };
}
