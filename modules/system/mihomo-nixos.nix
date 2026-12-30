{
  config,
  lib,
  pkgs,
  ...
}: let
  proxiesFile = config.sops.secrets.mihomo_proxies.path;

  credentialsDir = "/run/credentials/mihomo.service";

  configFile = pkgs.writeText "mihomo-config.yaml" (
    lib.replaceStrings ["@proxies_file@"] ["${credentialsDir}/providers.yaml"] (
      builtins.readFile ../shared/mihomo/config.yaml
    )
  );
in {
  sops.secrets.mihomo_proxies = {
    sopsFile = ../../secrets/mihomo.yaml;
    format = "yaml";
    key = "data";
    restartUnits = ["mihomo.service"];
  };

  services.mihomo = {
    enable = true;
    inherit configFile;
    tunMode = true;
  };

  systemd.services.mihomo = {
    environment = {
      SAFE_PATHS = credentialsDir;
    };
    serviceConfig.LoadCredential = lib.mkForce [
      "config.yaml:${configFile}"
      "providers.yaml:${proxiesFile}"
    ];
  };

  home-manager.sharedModules = [
    {home.packages = [pkgs.mihomo];}
  ];
}
