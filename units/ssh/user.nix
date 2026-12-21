{
  config,
  host,
  lib,
  vars,
  ...
}: {
  config = {
    programs.ssh.enable = true;

    home.file.".ssh/authorized_keys".text = "${vars.ssh.zinePublicKey}\n";

    sops.secrets.aliyun-01 = {
      sopsFile = ../../secrets/ssh-hosts.yaml;
    };

    sops.templates.ssh-hosts = {
      content = ''
        Host aliyun-01
          HostName ${config.sops.placeholder.aliyun-01}
          User root
      '';
    };

    programs.ssh.settings."*" = {};

    programs.ssh.extraConfig =
      ''
        Include ${config.sops.templates.ssh-hosts.path}
      ''
      + lib.optionalString (!host.platform.wsl) ''

        Host tianxuan
          HostName tianxuan.et.net
          User zine

        Host macbook-air-01
          HostName macbook-air-01.et.net
          User zine

        Host aliyun-01-et
          HostName aliyun-01.et.net
          User root

        Host tianxuan macbook-air-01 aliyun-01-et
          StrictHostKeyChecking accept-new
          ServerAliveInterval 30
          ServerAliveCountMax 3
      '';
  };
}
