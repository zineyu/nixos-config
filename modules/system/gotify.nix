{
  config,
  lib,
  ...
}: let
  domain = "gotify.zineyu.cn";
  port = 1245;
in {
  # GOTIFY_DEFAULTUSER_PASS（初始管理员密码）通过 environmentFile 注入，不进入 Nix store。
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

  # 向本机告警模块注册默认地址，避免 notify 模块硬编码端口。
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
