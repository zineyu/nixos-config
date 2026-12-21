{homeStateVersion, ...}: {
  home.stateVersion = homeStateVersion;

  programs.home-manager.enable = true;
}
