{
  host,
  lib,
  ...
}: {
  config = lib.mkIf (host.hasTag "gui") {
    programs.firefox.enable = true;
  };
}
