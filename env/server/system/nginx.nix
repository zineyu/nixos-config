{...}: {
  # nginx 本体属于 server 基线，不挂在某个可选服务上：各个 server unit 的
  # vhost 都会依赖它，recommendedProxySettings 与 ACME 默认配置也服务全部反代位置。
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
}
