{
  host,
  lib,
  pkgs,
  ...
}: {
  config = lib.mkIf (host.hasTag "gui" && host.form.pc && host.profile.personal && host.platform.linux) {
    home.packages = [pkgs.nixpaks.wechat];
  };
}
