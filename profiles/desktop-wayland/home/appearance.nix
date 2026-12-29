# Home Manager 侧外观联动：catppuccin/nix 原生支持的项目优先交给 catppuccin，
# 不支持的项目（Noctalia、Zen Browser、Qt、dconf 等）由 Stylix 自动配色。
{inputs, ...}: {
  imports = [inputs.catppuccin.homeModules.catppuccin];

  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "macchiato";
    accent = "blue";

    # 光标保留 BreezeX-Light（由 Stylix 统一配置）。
    cursors.enable = false;
    # Thunderbird 未在 Nix 中声明 profile，关闭 catppuccin.thunderbird 避免断言失败。
    thunderbird.enable = false;
  };

  # 以下 target 已由 catppuccin/nix 原生接管，关闭对应的 Stylix target 以避免冲突。
  stylix.targets = {
    bat.enable = false;
    btop.enable = false;
    fcitx5.enable = false;
    fish.enable = false;
    fzf.enable = false;
    gtk.enable = false;
    hyprlock.enable = false;
    kitty.enable = false;
    lazygit.enable = false;
    # mpv 由 uosc 写自己的配色（units/mpv），stylix 和 catppuccin 都不接管。
    mpv.enable = false;
    nixvim.enable = false;
    starship.enable = false;
    vscode.enable = false;
    yazi.enable = false;
    zathura.enable = false;
    zed.enable = false;
    zellij.enable = false;

    # 为 Zen Browser 指定默认 profile 以消除 Stylix 警告。
    zen-browser.profileNames = ["f03mub95.Default (release)"];
  };
}
