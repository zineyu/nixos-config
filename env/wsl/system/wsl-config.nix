# NixOS-WSL 专属设置。
{lib, ...}: {
  wsl = {
    enable = true;
    defaultUser = "zine";
  };

  # WSL 无需物理 TTY：禁用 getty@ 模板与 autovt@tty1，防止任何模块拉起 tty1。
  systemd.services."getty@".enable = lib.mkForce false;
  systemd.services."autovt@tty1".enable = lib.mkForce false;
}
