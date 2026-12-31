# 新机初始化时执行 `atuin login`（或从冷备 U 盘恢复 ~/.local/share/atuin/key）。
{...}: {
  programs.atuin = {
    enable = true;
    enableFishIntegration = true;
    settings = {
      sync_address = "https://atuin.zineyu.cn";
      filter_mode = "session";
      keymap_mode = "vim-insert";
    };
  };
}
