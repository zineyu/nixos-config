# mihomo 代理内核的用户级部分：CLI 本体。
#
# 系统级部分在 units/mihomo/（NixOS 用 systemd，nix-darwin 用 launchd），两者读
# 同一份 config.yaml。tianxuan 与 macbook-air-01 的 units.nix 都列出 mihomo，
# 所以两侧文件在一台机器上同时生效；WSL 工作站不列它。
{pkgs, ...}: {
  config = {
    home.packages = [pkgs.mihomo];
  };
}
