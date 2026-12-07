{pkgs, ...}: {
  config = {
    home.packages = [pkgs.nixpaks.wechat];
  };
}
