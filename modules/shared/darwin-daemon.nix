# nix-darwin LaunchDaemon 通用启动包装器：等待 sops 密文/模板与默认路由就绪后再 exec。
# 可执行文件经 launchd.daemons.<name>.command 交付时，nix-darwin 会自动注入
# `/bin/wait4path /nix/store` 包装，避免开机早于 /nix 卷挂载完成时启动失败。
{
  pkgs,
  name,
  checkFile,
  extraChecks ? "",
  execCmd,
}:
pkgs.writeShellScript name ''
  set -eu

  while ! {
    [ -r "${checkFile}" ] \
      && /sbin/route -n get default >/dev/null 2>&1${extraChecks}
  }; do
    /bin/sleep 5
  done

  exec ${execCmd}
''
