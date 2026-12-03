# 用户级桌面环境层（niri、DankMaterialShell、字体、图标等）。
#
# 广播-门控：被 modules/home-manager/default.nix 无条件导入（lib/mkSystem.nix 把
# 整棵树接入 home-manager.sharedModules），只有带 "gui" 标签的 Linux host 生效：
# niri 与 DankMaterialShell 是 Wayland 桌面，macOS 上求值不了，WSL 上也没有要接管的
# 图形会话。
{
  host,
  lib,
  pkgs,
  ...
}: let
  desktop = host.hasTag "gui" && host.platform.linux;
in {
  # lint-allow-imports-gate: niri / DankMaterialShell 在非 Wayland 平台求值不了，
  # 整棵桌面层只能按 gate 导入。第三方模块的门控理由见 modules/nixos/desktop/default.nix。
  imports = lib.optionals desktop [
    ./niri.nix
    ./dank-material-shell.nix
    ./env.nix
    ./fontconfig
    ./tela-icon-theme
    ./xdg-user-dirs
  ];

  home.packages = lib.optionals desktop (
    with pkgs; [
      # niri 下的 X11 与剪贴板工具
      xwayland-satellite
      wl-clipboard
      # niri 启动时用 wl-paste 把选区写进 cliphist，DMS 的剪贴板面板（Mod+V）读它
      cliphist
      # 复制后关掉应用，Wayland 选区随之消失；这个进程常驻持有最近一次内容
      wl-clip-persist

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
