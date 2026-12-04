{config, ...}: {
  # nginx 本体属于 server 基线，不挂在某个可选服务上：vaultwarden、atuin、
  # gotify、headplane 的 vhost 都依赖它，recommendedProxySettings 也服务全部
  # 反代位置。
  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    virtualHosts.${config.services.vaultwarden.domain}.enableACME = true;
  };
  security.acme = {
    acceptTerms = true;
    defaults.email = "admin@zineyu.com";
  };
}
