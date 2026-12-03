{pkgs, ...}: {
  config = {
    home.packages = [pkgs.difftastic];
  };
}
