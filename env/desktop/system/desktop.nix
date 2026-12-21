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

  users.users.zine.extraGroups = [
    "video"
    "render"
  ];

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

  catppuccin.sddm.enable = false;

  environment.systemPackages = [
    config.stylix.cursor.package
    sddm-astronaut
  ];

  programs.umbriel.enable = true;

  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;

    systemd = {
      enable = true;
      target = "umbriel-session.target";
    };
  };

  programs.hyprlock.enable = true;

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

  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
  };

  services.power-profiles-daemon.enable = lib.mkDefault true;

  services.fwupd.enable = true;

  systemd.oomd.enableUserSlices = true;
}
