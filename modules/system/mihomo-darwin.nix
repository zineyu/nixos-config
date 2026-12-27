# Mihomo 代理内核（nix-darwin 侧，同时通过 home-manager.sharedModules 交付 CLI）。
{
  config,
  lib,
  pkgs,
  ...
}: let
  stateDir = "/var/lib/mihomo";
  proxiesFile = config.sops.secrets.mihomo_proxies.path;

  configFile = pkgs.writeText "mihomo-config.yaml" (
    lib.replaceStrings ["@proxies_file@"] [proxiesFile] (
      builtins.readFile ../shared/mihomo/config.yaml
    )
  );

  launcher = import ../shared/darwin-daemon.nix {
    inherit pkgs;
    name = "mihomo-launcher";
    checkFile = proxiesFile;
    extraChecks = " \\\n      && /usr/bin/nc -z -G 3 223.5.5.5 53 >/dev/null 2>&1";
    execCmd = "${pkgs.mihomo}/bin/mihomo -d ${stateDir} -f ${configFile}";
  };
in {
  sops.secrets.mihomo_proxies = {
    sopsFile = ../../secrets/mihomo.yaml;
    format = "yaml";
    key = "data";
  };

  system.activationScripts.mihomo.text = ''
    install -d -m 0700 ${stateDir}
  '';

  launchd.daemons.mihomo = {
    command = "${launcher}";
    serviceConfig = {
      KeepAlive = true;
      RunAtLoad = true;
      ThrottleInterval = 30;
      ProcessType = "Background";
      EnvironmentVariables.SAFE_PATHS = lib.dirOf proxiesFile;
      StandardOutPath = "/var/log/mihomo.log";
      StandardErrorPath = "/var/log/mihomo.log";
    };
  };

  home-manager.sharedModules = [
    {home.packages = [pkgs.mihomo];}
  ];
}
