# SSH 客户端基础配置（主机真实地址来自 sops-nix；EasyTier *.et.net 别名由
# modules/shared/easytier.nix 在启用 EasyTier 的机器上自动注入）。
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
