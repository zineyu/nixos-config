# 用户级桌面环境层（Umbriel、Noctalia、字体、图标等）。
#
# 只有带 "gui" 标签的 Linux host 生效：Umbriel 与 Noctalia 是 Wayland 桌面，
# macOS 上求值不了，WSL 上也没有要接管的图形会话。
{
  extraLibs,
  host,
  lib,
  pkgs,
  ...
}: let
  desktop = host.hasTag "gui" && host.platform.linux;
in {
  # lint-allow-imports-gate: Umbriel / Noctalia 在非 Wayland 平台求值不了，
  # 整棵桌面层只能按 gate 导入。第三方模块的门控理由见 modules/nixos/desktop/default.nix。
  imports = lib.optionals desktop (extraLibs.scanPaths ./.);

  home.packages = lib.optionals desktop (
    with pkgs; [
      # Wayland 下的命令行剪贴板（wl-copy / wl-paste）；剪贴板历史由 Noctalia 自己
      # 通过 ext-data-control 记录，不需要 cliphist。
      wl-clipboard

      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      fira-code
      maple-mono.NF-CN
    ]
  );
}
