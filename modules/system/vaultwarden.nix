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
      DATABASE_URL = "postgresql:///vaultwarden?host=/run/postgresql";
      SIGNUPS_ALLOWED = false;
    };
  };

  services.nginx.virtualHosts.${domain}.enableACME = true;

  services.postgresql = {
    ensureDatabases = ["vaultwarden"];
    ensureUsers = [
      {
        name = "vaultwarden";
        ensureDBOwnership = true;
      }
    ];
  };

  systemd.services.vaultwarden = {
    after = ["postgresql.target"];
    requires = ["postgresql.target"];
  };

  # 向备份模块注册自身数据目录（依赖反转，backup 模块无需感知 vaultwarden）。
  my.backup.paths = ["/var/lib/vaultwarden"];
}
