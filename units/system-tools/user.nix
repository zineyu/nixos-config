{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      btop
      fastfetch
      kondo
      lnav
      ncdu
      nvtop
    ];
  };
}
