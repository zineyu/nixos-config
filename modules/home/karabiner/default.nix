# macOS 键位重映射：Karabiner-Elements 通过 homebrew cask 安装，规则文件由 Nix 管理。
{...}: {
  # 覆盖已有文件：旧配置与其 .backup 同时存在时，Home Manager 的备份检查会拒绝激活。
  xdg.configFile."karabiner/karabiner.json" = {
    source = ./karabiner.json;
    force = true;
  };
}
