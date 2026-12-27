# macOS 键位重映射：Karabiner-Elements 通过 homebrew cask 安装，规则文件由 Nix 管理。
{...}: {
  xdg.configFile."karabiner/karabiner.json".source = ./karabiner.json;
}
