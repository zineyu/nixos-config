{...}: let
  domain = "atuin.zineyu.cn";
  port = 8888;
in {
  # 数据库复用 env/server/system/postgresql.nix 声明的实例（unix socket + peer 认证），
  # database.createLocally 默认会追加 atuin 用户与数据库。
  services.atuin = {
    enable = true;
    # 客户端不能自助注册：账号需在服务端创建（首次部署时临时改为 true，
    # 注册完首个账号后改回 false）。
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
