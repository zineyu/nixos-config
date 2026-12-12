# 独立锁屏与空闲守护（hyprlock + hypridle），替代 Noctalia 内置锁屏。
#
# 配色由 catppuccin/nix（macchiato / blue）提供变量；系统侧在
# env/desktop/system/desktop.nix 启用了 programs.hyprlock（PAM）及开机自动锁屏。
{
  pkgs,
  lib,
  ...
}: {
  programs.hyprlock = {
    enable = true;

    settings = {
      general = {
        disable_loading_bar = true;
        hide_cursor = true;
        ignore_empty_input = true;
      };

      background = [
        {
          monitor = "";
          path = "/home/zine/Pictures/Wallpapers/five_minutes_of_silence_by_hangmoon_db6hy8f.jpg";
          blur_passes = 3;
          blur_size = 6;
          brightness = 0.75;
        }
      ];

      label = [
        {
          monitor = "";
          text = "$TIME";
          color = "$text";
          font_size = 72;
          font_family = "Inter";
          position = "0, 140";
          halign = "center";
          valign = "center";
        }
        {
          monitor = "";
          text = ''cmd[update:60000] date +"%A, %B %d"'';
          color = "$subtext0";
          font_size = 18;
          font_family = "Inter";
          position = "0, 70";
          halign = "center";
          valign = "center";
        }
      ];

      input-field = [
        {
          monitor = "";
          size = "280, 48";
          outline_thickness = 2;
          dots_size = 0.25;
          dots_spacing = 0.2;
          dots_center = true;
          outer_color = "$accent";
          inner_color = "$surface0";
          font_color = "$text";
          fade_on_empty = false;
          placeholder_text = "<i>Password...</i>";
          hide_input = false;
          check_color = "$accent";
          fail_color = "$red";
          fail_text = "<i>$FAIL <b>($ATTEMPTS)</b></i>";
          position = "0, -40";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };

  services.hypridle = {
    enable = true;
    systemdTarget = "umbriel-session.target";

    settings = {
      general = {
        lock_cmd = "${lib.getExe' pkgs.procps "pidof"} hyprlock || ${lib.getExe pkgs.hyprlock}";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "umbriel msg dpms-on";
      };

      listener = [
        {
          timeout = 300;
          on-timeout = "loginctl lock-session";
        }
        {
          timeout = 600;
          on-timeout = "umbriel msg dpms-off";
          on-resume = "umbriel msg dpms-on";
        }
      ];
    };
  };
}
