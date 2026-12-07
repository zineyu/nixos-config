{pkgs, ...}: {
  config = {
    home.packages = [pkgs.nixpaks.qq];
  };
}
