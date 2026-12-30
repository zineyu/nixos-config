{
  config,
  lib,
  ...
}: let
  domain = "gotify.zineyu.cn";
  port = 1245;
in {
  sops.secrets.gotify = {
    mode = "0400";
    restartUnits = ["gotify-server.service"];
  };

  services.gotify = {
    enable = true;
    environment = {
      GOTIFY_SERVER_PORT = port;
      GOTIFY_SERVER_LISTENADDR = "127.0.0.1";
    };
    environmentFiles = [config.sops.secrets.gotify.path];
  };

  my.notify.gotifyUrl = lib.mkDefault "http://127.0.0.1:${toString port}";

  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      proxyWebsockets = true;
    };
  };
}
