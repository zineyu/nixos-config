{pkgs, ...}: {
  system.primaryUser = "zine";

  users.knownUsers = ["zine"];

  users.users.zine = {
    name = "zine";
    uid = 501;
    home = "/Users/zine";
    shell = pkgs.fish;
  };

  # Let nix-darwin initialise its full environment before fish loads user
  # configuration. This includes the Home Manager per-user profile in PATH.
  programs.fish.enable = true;
}
