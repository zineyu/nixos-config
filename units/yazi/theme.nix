# 这里只保留唯一一处自己设定的值：preview 的语法高亮主题。上游默认是空字符串，
# 空值走 yazi 内置的 syntect 配色。其余 theme 值全部交给 yazi 内置预设（预设里
# 的颜色名由终端调色板解析，kitty 用的是 Catppuccin Macchiato）。不要再把上游的
# theme 全量抄进来，抄一次就冻结一个版本。
{lib}: {
  mgr.syntect_theme = lib.mkDefault "~/.config/yazi/Catppuccin-macchiato.tmTheme";
}
