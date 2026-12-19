{
  config,
  host,
  lib,
  vars,
  ...
}: {
  config = {
    programs.ssh.enable = true;

    # 本机（桌面）解密并生成 SSH alias 配置。
    # secrets/ssh-hosts.yaml 里只放 host -> 真实 IP/域名的映射，
    # 仓库里其他配置只保留非敏感别名。
    #
    # 各 host 的公钥授权：写入 ~/.ssh/authorized_keys（0644 非他人可写，
    # 满足 sshd StrictModes），私钥侧由 gpg-agent SSH 套接字提供。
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

    # ~/.ssh/config 由 home-manager（programs.ssh）生成，这里通过 Include 引入
    # sops-nix 渲染后的真实主机配置，避免直接对只读 store symlink 写入。
    # units/gnupg/user.nix 关掉了 enableDefaultConfig，HM 因此要求显式声明默认
    # host config（`settings."*"`）才允许写 extraConfig；空 attrset 就够。
    programs.ssh.settings."*" = {};

    # EasyTier 虚拟网成员别名：走 MagicDNS（*.et.net，由 100.100.100.101 解析）直连。
    # WSL 工作机不加入个人 EasyTier 网，不注入不可达的 *.et.net 别名。
    # StrictHostKeyChecking=accept-new 使脚本化场景首次连接不交互。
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
          # 弱网/休眠环境下及时探测连接死亡，避免终端挂死在假死连接上。
          ServerAliveInterval 30
          ServerAliveCountMax 3
      '';
  };
}
