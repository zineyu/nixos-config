{
  pkgs,
  vars,
  ...
}: {
  time.timeZone = "Asia/Shanghai";

  boot.kernelPackages = pkgs.linuxPackages_latest;

  sops = {
    defaultSopsFile = ../../secrets/aliyun-01.yaml;
    defaultSopsFormat = "yaml";
    age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
  };

  # Workaround for https://github.com/NixOS/nix/issues/8502
  services.logrotate.checkConfig = false;

  boot.tmp.cleanOnBoot = true;
  zramSwap.enable = true;
  networking.domain = "";
  users.users.root.openssh.authorizedKeys.keys = [
    vars.ssh.zinePublicKey
  ];
  system.stateVersion = "26.11";

  zine.services.sshd.vpnOnly = false;
  zine.services.easytier.isBootstrap = true;
}
