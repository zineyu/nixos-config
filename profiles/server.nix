# 服务器基础设施底座（nginx/ACME、PostgreSQL、fail2ban、防火墙、备份与告警）。
# 各业务服务通过 my.backup.paths / my.notify.gotifyUrl 向上注册，底座不反向硬编码业务。
{pkgs, ...}: {
  imports = [
    ../modules/system/backup.nix
    ../modules/system/notify.nix
  ];

  # 供 `nh os switch --target-host` 远程部署时展示目标机的闭包 diff。
  environment.systemPackages = [pkgs.dix];

  services.fail2ban.enable = true;

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      22
      80
      443
    ];
  };

  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    recommendedOptimisation = true;
    recommendedGzipSettings = true;
  };

  security.acme = {
    acceptTerms = true;
    defaults.email = "admin@zineyu.com";
  };

  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
  };
}
