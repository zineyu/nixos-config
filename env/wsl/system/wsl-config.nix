{lib, ...}: {
  wsl = {
    enable = true;
    defaultUser = "zine";
  };

  systemd.services."getty@".enable = lib.mkForce false;
  systemd.services."autovt@tty1".enable = lib.mkForce false;
}
