{
  pkgs,
  vars,
  ...
}: {
  imports = [
    ./hardware.nix
    ../../profiles/base/nixos.nix
    ../../profiles/server.nix
    ../../modules/system/atuin-server.nix
    ../../modules/system/easytier-nixos.nix
    ../../modules/system/gotify.nix
    ../../modules/system/luogu-checkin.nix
    ../../modules/system/mihomo-sub
    ../../modules/system/sshd-nixos.nix
    ../../modules/system/vaultwarden.nix
  ];

  time.timeZone = "Asia/Shanghai";

  boot.kernelPackages = pkgs.linuxPackages_latest;

  sops = {
    defaultSopsFile = ../../secrets/aliyun-01.yaml;
    defaultSopsFormat = "yaml";
    age = {
      keyFile = "/var/lib/sops-nix/key.txt";
      sshKeyPaths = [];
    };
  };

  # Workaround for https://github.com/NixOS/nix/issues/8502
  services.logrotate.checkConfig = false;

  boot.tmp.cleanOnBoot = true;
  zramSwap.enable = true;
  networking.domain = "";
  users.users.root.openssh.authorizedKeys.keys = [
    vars.ssh.personalPublicKey
  ];

  # 公网服务器：允许非虚拟网段经密钥登录（仍禁用密码）。
  my.sshd.vpnOnly = false;

  # EasyTier 公网引导 + 兜底中继节点（对外放行 TCP/UDP 11010）。
  my.easytier.isBootstrap = true;

  system.stateVersion = "26.11";
}
