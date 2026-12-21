{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      pigz
      unzip
      zip
    ];
  };
}
