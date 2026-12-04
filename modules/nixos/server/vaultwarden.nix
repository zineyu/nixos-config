{config, ...}: let
  domain = "vault.zineyu.cn";
in {
  sops.secrets.vaultwarden = {
    owner = "vaultwarden";
    group = "vaultwarden";
    mode = "0400";
    restartUnits = ["vaultwarden.service"];
  };

  services.vaultwarden = {
    enable = true;
    dbBackend = "postgresql";
    configureNginx = true;
    inherit domain;
    # ADMIN_TOKEN（argon2id PHC）通过 environmentFile 注入，不进入 Nix store
    environmentFile = config.sops.secrets.vaultwarden.path;
    config = {
      # 使用独立声明的 PostgreSQL 实例（见 postgresql.nix），
      # 通过 unix socket + peer 认证连接，无需密码
      DATABASE_URL = "postgresql:///vaultwarden?host=/run/postgresql";
      # 客户端不能自助注册：首个账号需临时放开 SIGNUPS_ALLOWED 创建，
      # 之后保持 false。
      SIGNUPS_ALLOWED = false;
    };
  };

  systemd.services.vaultwarden = {
    after = ["postgresql.target"];
    requires = ["postgresql.target"];
  };
}
