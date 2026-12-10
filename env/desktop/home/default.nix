# 用户级桌面环境层（Umbriel、Noctalia、字体、图标等）。
#
# 只有把它列进 hosts/<hostname>/envs.nix 的 Linux 主机会导入这个文件：
# Umbriel 与 Noctalia 是 Wayland 桌面，macOS 上求值不了，WSL 上也没有要接管的
# 图形会话。列出即启用，这里不再判断 host。
{
  extraLibs,
  pkgs,
  ...
}: {
  imports = extraLibs.scanPaths ./.;

  home.packages = with pkgs; [
    # Wayland 下的命令行剪贴板（wl-copy / wl-paste）；剪贴板历史由 Noctalia 自己
    # 通过 ext-data-control 记录，不需要 cliphist。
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
