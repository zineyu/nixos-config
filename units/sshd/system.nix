{
  config,
  lib,
  ...
}: let
  cfg = config.zine.services.sshd;
  peers = import ../easytier/peers.nix;
in {
  options.zine.services.sshd.vpnOnly = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      是否仅允许 EasyTier 虚拟网段（10.126.126.0/24）的 SSH 登录。
      默认 true；需要公网 SSH 的主机在 hosts/<hostname>/system.nix 中设为 false。
    '';
  };

  config = {
    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "prohibit-password";
      };
      extraConfig = lib.mkIf cfg.vpnOnly (lib.mkAfter ''
        Match Address *,!${peers.cidr}
          DenyUsers *
      '');
    };
  };
}
