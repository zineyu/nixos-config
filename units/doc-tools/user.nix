{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      glow
      hugo
      imagemagick
      pandoc
      d2
    ];
  };
}
