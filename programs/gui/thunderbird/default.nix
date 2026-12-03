{
  host,
  lib,
  ...
}: {
  config = lib.mkIf (host.hasTag "gui") {
    programs.thunderbird.enable = true;
  };
}
