{...}: {
  programs.noctalia = {
    enable = true;
    settings = import ./config.nix;

    checkConfig = true;
  };
}
