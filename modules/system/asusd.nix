# https://asus-linux.org/manual/asusctl-manual/
{lib, ...}: {
  services.asusd.enable = true;

  systemd.services.asus-shutdown.serviceConfig.SendSIGKILL = lib.mkForce true;
}
