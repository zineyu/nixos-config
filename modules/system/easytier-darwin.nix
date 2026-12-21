# EasyTier 去中心化 P2P Mesh 虚拟网络（nix-darwin 侧）。
{
  config,
  pkgs,
  ...
}: let
  configPath = config.sops.templates."easytier.toml".path;
  launcher = import ../shared/darwin-daemon.nix {
    inherit pkgs;
    name = "easytier-launcher";
    checkFile = configPath;
    execCmd = ''${pkgs.easytier}/bin/easytier-core -c "${configPath}"'';
  };
in {
  imports = [../shared/easytier.nix];

  environment.systemPackages = [pkgs.easytier];

  launchd.daemons.easytier = {
    command = "${launcher}";
    serviceConfig = {
      KeepAlive = true;
      RunAtLoad = true;
      ThrottleInterval = 30;
      ProcessType = "Background";
      StandardOutPath = "/var/log/easytier.log";
      StandardErrorPath = "/var/log/easytier.log";
    };
  };
}
