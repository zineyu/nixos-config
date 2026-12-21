{...}: let
  domain = "atuin.zineyu.cn";
  port = 8888;
in {
  services.atuin = {
    enable = true;
    openRegistration = false;
    host = "127.0.0.1";
    inherit port;
  };

  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      proxyWebsockets = true;
    };
  };
}
