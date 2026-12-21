{
  config,
  lib,
  osConfig ? {},
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) isLinux isDarwin;
  isWsl = osConfig.wsl.enable or false;

  signingKey = "23D4E0D603C3F90E";
  authKeygrip = "84C651B9903AAD75F84998E29EF4E65DD4264F6F";
  primaryFingerprint = "B6F9CB026D8DE746C15944E8DDA2A8ACF741A8CD";
  systemctl =
    if isLinux
    then config.systemd.user.systemctlPath
    else null;
  sopsNixExecStart =
    if isLinux
    then lib.escapeShellArgs config.systemd.user.services.sops-nix.Service.ExecStart
    else lib.escapeShellArg config.launchd.agents.sops-nix.config.Program;

  pinentryW32 = pkgs.callPackage ../../pkgs/pinentry-w32/package.nix {};

  # 图形化 pinentry 需要 DISPLAY 或 WAYLAND_DISPLAY 指向一个活着的合成器。
  # 先用无害的 BYE 探测 pinentry-qt 能否初始化显示，失败则回退到终端 curses。
  pinentryDispatch = pkgs.writeShellScriptBin "pinentry" ''
    if [ -n "''${WAYLAND_DISPLAY:-}''${DISPLAY:-}" ]; then
      if (printf 'BYE\n' | ${pkgs.coreutils}/bin/timeout 1 ${pkgs.pinentry-qt}/bin/pinentry-qt) >/dev/null 2>&1; then
        exec ${pkgs.pinentry-qt}/bin/pinentry-qt "$@"
      fi
      echo "pinentry: GUI display unreachable (WAYLAND_DISPLAY=''${WAYLAND_DISPLAY:-}, DISPLAY=''${DISPLAY:-}), falling back to pinentry-curses" >&2
    fi
    exec ${pkgs.pinentry-curses}/bin/pinentry "$@"
  '';

  importGnuPGPrivateKey = pkgs.writeShellScript "import-gnupg-private-key" ''
      set -eu

      secret=${lib.escapeShellArg config.sops.secrets.gnupg_private_key.path}
      if [ ! -r "$secret" ]; then
        echo "Skipping GnuPG private key import: decrypted sops secret is not readable at $secret" >&2
        exit 0
      fi

      export GNUPGHOME=${lib.escapeShellArg config.programs.gpg.homedir}
      mkdir -m 700 -p "$GNUPGHOME"

      ${pkgs.gnupg}/bin/gpg --batch --yes --import "$secret"

      ownertrustFile=$(mktemp)
      trap 'rm -f "$ownertrustFile"' EXIT
      cat > "$ownertrustFile" <<'EOF'
    ${primaryFingerprint}:6:
    EOF
      ${pkgs.gnupg}/bin/gpg --batch --yes --import-ownertrust "$ownertrustFile"
  '';
in {
  sops = {
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
    defaultSopsFile = ../../secrets/gnupg.yaml;
    defaultSopsFormat = "yaml";

    secrets.gnupg_private_key = {
      mode = "0400";
    };
  };

  home.activation.sops-nix = lib.mkForce (
    lib.hm.dag.entryAfter ["writeBoundary"] (
      if isLinux
      then ''
        export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
        systemdStatus=$(${systemctl} --user is-system-running 2>&1 || true)

        if [[ $systemdStatus == 'running' || $systemdStatus == 'degraded' ]] \
          && ${systemctl} --user cat sops-nix.service >/dev/null 2>&1; then
          ${systemctl} restart --user sops-nix
        else
          run ${sopsNixExecStart}
        fi

        unset systemdStatus
      ''
      else ''
        export PATH="''${PATH:+$PATH:}/usr/bin:/bin:/usr/sbin:/sbin"
        run ${sopsNixExecStart}
      ''
    )
  );

  programs.gpg = {
    enable = true;
    settings = {
      default-key = signingKey;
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
    maxCacheTtl = 2592000;
    maxCacheTtlSsh = 2592000;
    sshKeys = [authKeygrip];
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

  programs.ssh = {
    enableDefaultConfig = false;
    # HM 要求关闭 enableDefaultConfig 后显式声明默认 host 块才能写 extraConfig。
    settings."*" = lib.mkDefault {};
  };

  systemd.user.services.import-gnupg-private-key = lib.mkIf isLinux {
    Unit = {
      Description = "Import GnuPG private key from sops-nix";
      After = ["sops-nix.service"];
      Requires = ["sops-nix.service"];
    };

    Service = {
      Type = "oneshot";
      ExecStart = toString importGnuPGPrivateKey;
    };

    Install.WantedBy = ["default.target"];
  };

  home.activation.importGnuPGPrivateKey =
    lib.hm.dag.entryAfter
    [
      "sops-nix"
      "createGpgHomedir"
    ]
    ''
      run ${importGnuPGPrivateKey}
    '';
}
