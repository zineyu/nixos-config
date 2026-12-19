{
  pkgs,
  vars,
  ...
}: {
  time.timeZone = "Asia/Shanghai";

  boot.kernelPackages = pkgs.linuxPackages_latest;

  # 系统级 secret 的默认密文文件属于机器接线：模块只声明 secret 名与权限，
  # 不绑定某台主机的密文路径，新增 server 时不会被指向 aliyun 的 key。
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

  # 公网服务器：允许非虚拟网段经密钥登录（仍禁用密码，见 units/sshd/system.nix）。
  zine.services.sshd.vpnOnly = false;

  # EasyTier 公网引导 + 兜底中继节点（对外放行 TCP/UDP 11010）。
  zine.services.easytier.isBootstrap = true;
}
