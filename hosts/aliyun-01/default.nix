# Host module for the `aliyun-01` machine（常驻服务器）。
#
# 服务器模块树由 form.server 门控，Docker 是每台 NixOS host 的基线，Tailscale 与
# sshd 由 profile（personal）门控；本文件
# 只写机器事实、服务参数、secret 接线与部署 workaround。该 host 没有
# User Environment（未置 userEnvironment），因此没有 ./home.nix。
{
  config,
  lib,
  pkgs,
  vars,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
  ];

  # 物理服务器使用最新 mainline 内核；内核/引导属于主机属性。
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # 系统级 secret 的默认密文文件属于机器接线：模块只声明 secret 名与权限，
  # 不绑定某台主机的密文路径，新增 server 时不会被指向 aliyun 的 key。
  sops = {
    defaultSopsFile = ../../secrets/aliyun-01.yaml;
    defaultSopsFormat = "yaml";
    age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
    secrets.luogo_checkin = {
      owner = "luogo_checkin";
      group = "luogo_checkin";
      mode = "0400";
    };
  };

  services.luogo_checkin = {
    enable = true;
    environmentFile = config.sops.secrets.luogo_checkin.path;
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

  # Workaround: dbus-broker (system and user) reloads/restarts during deploy-rs
  # activation break the D-Bus bus and cause the deployment to fail. Ignore all
  # unit changes at switch time; the bus will be updated on the next reboot.
  #
  # FIXME: 失效条件 —— deploy-rs 激活不再重启/reload dbus-broker，或该问题在
  # 上游修复时，删掉下面两段 mkForce。验证方法：删掉后用一次不重启的 deploy
  # 确认 deployment 不失败。保留一天就多一天的代价：dbus-broker 自身的配置变更
  # 要等下次重启才生效。
  systemd.services.dbus-broker = {
    reloadIfChanged = lib.mkForce false;
    restartIfChanged = lib.mkForce false;
    stopIfChanged = lib.mkForce false;
    serviceConfig = {
      ExecReload = lib.mkForce "";
    };
  };

  systemd.user.services.dbus-broker = {
    reloadIfChanged = lib.mkForce false;
    restartIfChanged = lib.mkForce false;
    stopIfChanged = lib.mkForce false;
    serviceConfig = {
      ExecReload = lib.mkForce "";
    };
  };
}
