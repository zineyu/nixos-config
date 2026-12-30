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
