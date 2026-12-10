# 全局配色与外观（catppuccin/nix 优先 + Stylix 兜底）：
# - catppuccin/nix 负责原生支持的应用与系统组件（GRUB、Plymouth 等）
# - Stylix 负责 catppuccin/nix 未覆盖的部分（Noctalia、Zen Browser、Qt、字体、图标等）
#
# stylix.nixosModules.stylix 会自动将 Stylix 注入 Home Manager；catppuccin 的
# Home Manager 模块在 env/desktop/home/appearance.nix 中导入。
{
  inputs,
  pkgs,
  ...
}: let
  breezex-cursor = pkgs.callPackage ../../../units/breezex-cursor/package.nix {};
in {
  imports = [
    inputs.catppuccin.nixosModules.catppuccin
    inputs.stylix.nixosModules.stylix
  ];

  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "macchiato";
    accent = "blue";
    # Plymouth 改用 adi1090x-plymouth-themes（rings），见 hosts/tianxuan/system.nix。
    plymouth.enable = false;
  };

  stylix = {
    enable = true;
    autoEnable = true;
    enableReleaseChecks = false;
    polarity = "dark";
    base16Scheme = "${pkgs.base16-schemes}/share/themes/catppuccin-macchiato.yaml";

    cursor = {
      package = breezex-cursor;
      name = "BreezeX-Light";
      size = 24;
    };

    icons = {
      enable = true;
      package = pkgs.papirus-icon-theme;
      dark = "Papirus-Dark";
      light = "Papirus-Light";
    };

    fonts = {
      sansSerif = {
        package = pkgs.inter;
        name = "Inter";
      };
      serif = {
        package = pkgs.noto-fonts-cjk-serif;
        name = "Noto Serif CJK SC";
      };
      monospace = {
        package = pkgs.maple-mono.NF-CN;
        name = "Maple Mono NF CN";
      };
      emoji = {
        package = pkgs.noto-fonts-color-emoji;
        name = "Noto Color Emoji";
      };
    };

    # GRUB 与 Plymouth 由 catppuccin/nix 原生模块接管。
    targets = {
      grub.enable = false;
      plymouth.enable = false;
    };
  };
}
