# mihomo 代理内核的用户级部分：CLI 本体。
#
# 系统级部分在 modules/shared/mihomo/（NixOS 用 systemd，nix-darwin 用 launchd），两者读
# 同一份 config.yaml。同一个标签在 programs/ 与 modules/ 两侧都必须有 owner，
# 否则用户级那一半只能靠 Machine File 手装——macbook-air-01 之前就是这样
# （`home.packages = [ pkgs.mihomo ]`），那是差异分轴要消灭的泄漏。
{
  host,
  lib,
  pkgs,
  ...
}: {
  # 门控镜像系统侧（modules/shared/mihomo/*）：只有跑 mihomo 服务的主机才需要
  # 这个 CLI。写成 `!wsl || !server` 会恒为真，WSL 工作站会装上一个没有服务、
  # 也没有配置的代理内核。
  config = lib.mkIf (host.form.pc && !host.platform.wsl) {
    home.packages = [pkgs.mihomo];
  };
}
