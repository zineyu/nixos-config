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
}
