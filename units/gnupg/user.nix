{
  config,
  host,
  lib,
  pkgs,
  ...
}: let
  signingKey = "23D4E0D603C3F90E";
  authKeygrip = "84C651B9903AAD75F84998E29EF4E65DD4264F6F";
  primaryFingerprint = "B6F9CB026D8DE746C15944E8DDA2A8ACF741A8CD";
  systemctl =
    if pkgs.stdenv.hostPlatform.isLinux
    then config.systemd.user.systemctlPath
    else null;
  sopsNixExecStart =
    if pkgs.stdenv.hostPlatform.isLinux
    then lib.escapeShellArgs config.systemd.user.services.sops-nix.Service.ExecStart
    else lib.escapeShellArg config.launchd.agents.sops-nix.config.Program;

  # 图形化 pinentry 需要 DISPLAY 或 WAYLAND_DISPLAY 指向一个活着的合成器。即使变量非空，
  # 端点也可能已不可达（例如 WSLg 崩溃残留死 socket、合成器已退出或 SSH 继承了过期变量），
  # 此时直接 exec GUI 版只会崩溃并导致签名与解密整体不可用。分派脚本先用无害的 BYE 探测
  # pinentry-qt 能否初始化显示，失败则回退到终端 curses。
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
  config = {
    sops = {
      age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
      defaultSopsFile = ../../secrets/gnupg.yaml;
      defaultSopsFormat = "yaml";

      secrets.gnupg_private_key = {
        mode = "0400";
      };
    };

    # sops-nix tries to reload its service during activation before Home Manager
    # has installed the service definition on a first generation. Run the generated
    # script directly when the service is unavailable. On Darwin, setupLaunchAgents
    # always runs later in the activation DAG, so the plist cannot be bootstrapped
    # here yet.
    home.activation.sops-nix = lib.mkForce (
      lib.hm.dag.entryAfter ["writeBoundary"] (
        if pkgs.stdenv.hostPlatform.isLinux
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
      # 口令缓存的最长寿命：agent 常驻到注销/重启，这里的值决定“每隔多久要重新
      # 输一次口令”。30 天足够让日常 push/commit 全程无提示，又不会让解锁后的
      # 私钥长期驻留在内存里。需要更久就调大，想每次都要口令就调回 7200。
      maxCacheTtl = 2592000;
      maxCacheTtlSsh = 2592000;
      sshKeys = [authKeygrip];
      # darwin 用系统钥匙串弹窗。Linux 桌面与 WSL 走图形化：gnome3 版要 gnome-keyring
      # 提供 Gcr prompter（仓库里没有，选了只会退化成 curses 并打一行
      # “No Gcr System Prompter available” 告警），所以桌面用 Qt 版，niri/Wayland 下原生。
      # WSL 经 WSLg 显示，端点是否可达由 pinentryDispatch 在运行时判断。
      # 其余 Linux（服务器）保持 curses，配合下面登记的 startup tty 在终端里输入口令。
      pinentry.package =
        if host.platform.darwin
        then pkgs.pinentry_mac
        else if host.platform.linux
        then pinentryDispatch
        else pkgs.pinentry-curses;
    };

    # gpg-agent 的 ssh 通道拿不到调用方的终端，签名前把 curses pinentry 当成
    # 无终端可用，于是以 ENOTTY 拒绝签名（ssh 侧表现为 "agent refused operation"，
    # jj git push 就停在 Permission denied (publickey)）。下面在可能用到 agent 的
    # 命令执行前，把当前终端登记成 agent 的 startup tty，口令提示才会落在该终端；
    # 缓存有效期内不再询问。
    xdg.configFile = lib.mkIf host.platform.linux (
      {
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
      }
      # WSLg 把 Wayland/X11 端点注入登录 shell，但不导入 systemd --user；仅在交互 shell
      # 里实际存在非空变量时按需导入，避免静态写死导致未开 WSLg 或 SSH 会话误判。
      // lib.optionalAttrs host.platform.wsl {
        "fish/conf.d/wsl-display.fish".text = ''
          if status is-interactive
              set -l display_vars
              test -n "$WAYLAND_DISPLAY"; and set -a display_vars WAYLAND_DISPLAY
              test -n "$DISPLAY"; and set -a display_vars DISPLAY
              if test (count $display_vars) -gt 0
                  ${systemctl} --user import-environment $display_vars >/dev/null 2>&1
              end
          end
        '';
      }
    );

    programs.ssh = {
      enableDefaultConfig = false;
    };

    systemd.user.services.import-gnupg-private-key = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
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
  };
}
