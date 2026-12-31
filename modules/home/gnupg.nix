{
  config,
  lib,
  osConfig ? {},
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) isLinux isDarwin;
  isWsl = osConfig.wsl.enable or false;
  cfg = config.my.gnupg;

  pinentryW32 = pkgs.callPackage ../../pkgs/pinentry-w32/package.nix {};

  pinentryDispatch = pkgs.writeShellScriptBin "pinentry" ''
    if [ -n "''${WAYLAND_DISPLAY:-}''${DISPLAY:-}" ]; then
      if (printf 'BYE\n' | ${pkgs.coreutils}/bin/timeout 1 ${pkgs.pinentry-qt}/bin/pinentry-qt) >/dev/null 2>&1; then
        exec ${pkgs.pinentry-qt}/bin/pinentry-qt "$@"
      fi
      echo "pinentry: GUI display unreachable (WAYLAND_DISPLAY=''${WAYLAND_DISPLAY:-}, DISPLAY=''${DISPLAY:-}), falling back to pinentry-curses" >&2
    fi
    exec ${pkgs.pinentry-curses}/bin/pinentry "$@"
  '';
in {
  options.my.gnupg = {
    signingKey = lib.mkOption {
      type = lib.types.str;
      default = "39115A59CAA4AA73!";
      description = "当前主机用于 Git / JJ / GPG 默认签名的子密钥 ID（带 ! 固定子密钥）。";
    };

    authKeygrip = lib.mkOption {
      type = lib.types.str;
      default = "0D048CA39687A129608157463574F27E82737AA9";
      description = "当前主机通过 gpg-agent 暴露给 SSH 的认证子密钥 Keygrip。";
    };
  };

  config = {
    programs.gpg = {
      enable = true;
      settings = {
        default-key = cfg.signingKey;
        keyid-format = "0xlong";
        no-emit-version = true;
        no-comments = true;
        personal-digest-preferences = "SHA512 SHA384 SHA256";
        cert-digest-algo = "SHA512";
        default-preference-list = "SHA512 SHA384 SHA256 AES256 AES192 AES ZLIB BZIP2 ZIP Uncompressed";
      };
      dirmngrSettings = {
        keyserver = "hkps://keys.openpgp.org";
      };
    };

    services.gpg-agent = {
      enable = true;
      enableSshSupport = true;
      enableExtraSocket = true;
      enableFishIntegration = true;
      defaultCacheTtl = 1800;
      defaultCacheTtlSsh = 1800;
      maxCacheTtl = 86400;
      maxCacheTtlSsh = 86400;
      sshKeys = [cfg.authKeygrip];
      pinentry.package =
        if isDarwin
        then pkgs.pinentry_mac
        else if isWsl
        then pinentryW32
        else if isLinux
        then pinentryDispatch
        else pkgs.pinentry-curses;
    };

    xdg.configFile = lib.mkIf isLinux {
      "fish/conf.d/gpg-agent-tty.fish".text = ''
        function __gpg_agent_update_tty --on-event fish_preexec
            string match -qr '^\s*(git|jj|ssh|scp|sftp|rsync|gpg)\b' -- $argv[1]; or return

            set -l ttyname (command tty 2>/dev/null)
            test "$ttyname" != "not a tty" -a -n "$ttyname"; or set ttyname $GPG_TTY
            test -n "$ttyname"; or return
            test "$ttyname" != "not a tty"; or return

            set -gx GPG_TTY $ttyname
            command gpg-connect-agent UPDATESTARTUPTTY /bye >/dev/null 2>&1
        end
      '';
    };
  };
}
