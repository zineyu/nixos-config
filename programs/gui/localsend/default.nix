{
  host,
  lib,
  pkgs,
  ...
}: {
  config = lib.mkIf (host.hasTag "gui" && host.form.pc && host.profile.personal) {
    home.packages = [pkgs.localsend];
  };
}
