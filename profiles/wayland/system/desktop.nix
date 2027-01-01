{
  config,
  lib,
  pkgs,
  ...
}: let
  sddm-astronaut =
    (pkgs.sddm-astronaut.override {
      embeddedTheme = "astronaut";
      themeConfig = {
        ScreenWidth = "2560";
        ScreenHeight = "1440";
        Font = "Inter";
        FontSize = "14";
        RoundCorners = "16";
        FormPosition = "left";
        VirtualKeyboardPosition = "left";
        Background = "Backgrounds/wallpaper.jpg";
      };
    }).overrideAttrs (old: {
      postInstall =
        (old.postInstall or "")
        + ''
          chmod u+w $out/share/sddm/themes/sddm-astronaut-theme/Backgrounds
          install -Dm644 ${../wallpaper.jpg} $out/share/sddm/themes/sddm-astronaut-theme/Backgrounds/wallpaper.jpg
        '';
    });
in {
  services.libinput.enable = true;

  # 桌面硬件访问权限（GPU / DRM / 硬件解码）。
  users.users.zine.extraGroups = [
    "video"
    "render"
  ];

  # 登录界面：开启自动登录直接进入 Umbriel，再由 noctalia-autolock 立即锁屏；
  # 保留 SDDM（Wayland 后端）作为注销或锁屏失败退出会话时的兜底登录界面。
  services.displayManager = {
    defaultSession = "umbriel";
    autoLogin = {
      enable = true;
      user = "zine";
    };
    sddm = {
      enable = true;
      package = pkgs.kdePackages.sddm;
      wayland.enable = true;
      theme = "sddm-astronaut-theme";
      extraPackages = with pkgs; [
        kdePackages.qtmultimedia
        kdePackages.qtsvg
        kdePackages.qtvirtualkeyboard
        sddm-astronaut
      ];
      settings.Theme = {
        CursorTheme = config.stylix.cursor.name;
        CursorSize = config.stylix.cursor.size;
      };
    };
  };

  # 关闭 catppuccin.sddm，避免 autoEnable 覆盖 sddm-astronaut-theme。
  catppuccin.sddm.enable = false;

  environment.systemPackages = [
    config.stylix.cursor.package
    sddm-astronaut
  ];

  # Umbriel 是合成器，Noctalia 是它的 shell：合成器由会话启动（umbriel.service
  # 拉 umbriel-session.target），shell 作为 user 服务挂在同一个 target 上。
  programs.umbriel.enable = true;

  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;

    systemd = {
      enable = true;
      target = "umbriel-session.target";
    };
  };

  # 启用系统级 hyprlock 支持（提供 /etc/pam.d/hyprlock 认证规则）。
  programs.hyprlock.enable = true;

  # NixOS 的 programs.hyprlock 模块会强制开启 services.hypridle 并把 hyprland
  # 拉进系统闭包；空闲守护改由 Home Manager 的 swayidle 负责，这里显式禁用。
  services.hypridle.enable = lib.mkForce false;

  # 自动登录进桌面后立即通过 hyprlock 锁屏；若锁屏启动失败或异常退出则停止会话
  # （SDDM 默认 Relogin=false，会安全退回登录界面而不会死循环）。
  systemd.user.services.hyprlock-autolock = {
    description = "Lock session with hyprlock immediately after auto-login";
    after = ["umbriel.service"];
    partOf = ["umbriel-session.target"];
    wantedBy = ["umbriel-session.target"];
    restartIfChanged = false;
    serviceConfig = {
      Type = "simple";
      Restart = "no";
      ExecStart = lib.getExe (pkgs.writeShellApplication {
        name = "hyprlock-autolock";
        text = ''
          if ! ${lib.getExe config.programs.hyprlock.package}; then
            ${pkgs.systemd}/bin/systemctl --user stop umbriel-session.target
            exit 1
          fi
        '';
      });
    };
  };

  # portal 的 [preferred] 配置由 xdg-desktop-portal-umbriel 自带（default=umbriel;gtk），
  # programs.umbriel 已经把它装进 configPackages；这里只补上 gtk 后端（FileChooser 等）。
  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
  };

  # AMD / 现代笔记本使用 power-profiles-daemon（与 Noctalia 电源配置面板集成）。
  services.power-profiles-daemon.enable = lib.mkDefault true;

  # UEFI / NVMe 等外设固件更新支持。
  services.fwupd.enable = true;

  # 保护桌面会话：内存耗尽时优先回收用户态高占用进程，避免整机假死。
  systemd.oomd.enableUserSlices = true;
}
