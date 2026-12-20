# 服务器子系统。列出即启用：只有把 "server" 写进 hosts/<hostname>/envs.nix
# 的主机导入这个文件。
#
# 叶子互相依赖同一组 server 选项（nginx 的 ACME、postgres 实例），所以单位是整棵
# 子树。单例服务（带域名与自己的状态）不在这里，它们是有身份差异的 unit。
{
  extraLibs,
  pkgs,
  ...
}: {
  imports = extraLibs.scanPaths ./.;

  # 供 `nh os switch --target-host` 远程部署时展示目标机的闭包 diff。
  environment.systemPackages = [pkgs.dix];
}
