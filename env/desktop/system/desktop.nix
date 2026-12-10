{pkgs, ...}: let
  breezex-cursor = pkgs.callPackage ../../../units/breezex-cursor/package.nix {};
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
          install -Dm644 ${./wallpaper.jpg} $out/share/sddm/themes/sddm-astronaut-theme/Backgrounds/wallpaper.jpg
        '';
    });
in {
  services.libinput.enable = true;

  # 登录界面：SDDM（Wayland 后端）+ sddm-astronaut-theme。
  services.displayManager.sddm = {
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
      CursorTheme = "BreezeX-Light";
      CursorSize = 24;
    };
  };

  # 关闭 catppuccin.sddm，避免 autoEnable 覆盖 sddm-astronaut-theme。
  catppuccin.sddm.enable = false;

  environment.systemPackages = [
    breezex-cursor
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

  # portal 的 [preferred] 配置由 xdg-desktop-portal-umbriel 自带（default=umbriel;gtk），
  # programs.umbriel 已经把它装进 configPackages；这里只补上 gtk 后端（FileChooser 等）。
  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
  };
}
