{
  extraLibs,
  pkgs,
  ...
}: {
  imports = extraLibs.scanPaths ./.;

  home.packages = with pkgs; [
    wl-clipboard

    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    noto-fonts-color-emoji
    inter
    fira-code
    maple-mono.NF-CN
  ];
}
