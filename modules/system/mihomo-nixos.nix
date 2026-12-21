# Mihomo 代理内核（NixOS 侧，同时通过 home-manager.sharedModules 交付 CLI）。
{
  config,
  lib,
  pkgs,
  ...
}: let
  proxiesFile = config.sops.secrets.mihomo_proxies.path;

  # nixpkgs 的 services.mihomo 以 DynamicUser 运行，配置经 LoadCredential 放进
  # /run/credentials/mihomo.service（属主是该动态用户）。代理 provider 文件不能
  # 直接从 root-only 的 /run/secrets 读取，因此也作为 credential 一起挂载。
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
