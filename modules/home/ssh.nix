{
  config,
  vars,
  ...
}: {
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

  programs.ssh.extraConfig = ''
    Include ${config.sops.templates.ssh-hosts.path}
  '';
}
