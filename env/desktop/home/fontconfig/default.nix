{pkgs, ...}: {
  fonts.fontconfig = {
    enable = true;
    defaultFonts = {
      sansSerif = [
        "Inter"
        "Noto Sans CJK SC"
        "Noto Sans"
        "DejaVu Sans"
      ];
      serif = [
        "Noto Serif"
        "Noto Serif CJK SC"
        "DejaVu Serif"
      ];
      monospace = [
        "Maple Mono NF CN"
        "DejaVu Sans Mono"
        "Noto Sans Mono"
      ];
      emoji = ["Noto Color Emoji"];
    };
  };

  xdg.configFile = {
    "fontconfig" = {
      source = ./config;
      recursive = true;
    };

    "fontconfig/conf.d/10-sub-pixel-rgb.conf".source = "${pkgs.fontconfig}/share/fontconfig/conf.avail/10-sub-pixel-rgb.conf";
  };
}
