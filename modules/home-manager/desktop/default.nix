# 用户级桌面环境层（Umbriel、Noctalia、字体、图标等）。
#
# 广播-门控：被 modules/home-manager/default.nix 无条件导入（lib/mkSystem.nix 把
# 整棵树接入 home-manager.sharedModules），只有带 "gui" 标签的 Linux host 生效：
# Umbriel 与 Noctalia 是 Wayland 桌面，macOS 上求值不了，WSL 上也没有要接管的
# 图形会话。
{
  host,
  lib,
  pkgs,
  ...
}: let
  desktop = host.hasTag "gui" && host.platform.linux;
in {
  # lint-allow-imports-gate: Umbriel / Noctalia 在非 Wayland 平台求值不了，
  # 整棵桌面层只能按 gate 导入。第三方模块的门控理由见 modules/nixos/desktop/default.nix。
  imports = lib.optionals desktop [
    ./umbriel.nix
    ./noctalia.nix
    ./env.nix
    ./fontconfig
    ./tela-icon-theme
    ./xdg-user-dirs
  ];

  home.packages = lib.optionals desktop (
    with pkgs; [
      # Wayland 下的命令行剪贴板（wl-copy / wl-paste）；剪贴板历史由 Noctalia 自己
      # 通过 ext-data-control 记录，不需要 cliphist。
      wl-clipboard

      # 字体
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      fira-code
      maple-mono.NF-CN
    ]
  );
}
