{...}: {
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
