# 独立锁屏与空闲守护（hyprlock + hypridle），替代 Noctalia 内置锁屏。
#
# 配色由 catppuccin/nix（macchiato / blue）提供变量（关闭其默认布局以免覆盖），
# 字体、圆角与磨砂质感对齐 Umbriel 与 Noctalia 的桌面风格。
{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.zine.programs.hyprlock;
  scale = n: builtins.floor (n * cfg.fontScale);
  lockIfIdle = pkgs.writeShellScript "hypridle-lock-if-idle" ''
    if ${lib.getExe pkgs.playerctl} -a status 2>/dev/null | grep -qx Playing; then
      exit 0
    fi
    exec loginctl lock-session
  '';
  batteryStatus = pkgs.writeShellScript "hyprlock-battery" ''
    for bat in /sys/class/power_supply/BAT*; do
      [ -r "$bat/capacity" ] || continue
      cap=$(cat "$bat/capacity")
      status=$(cat "$bat/status" 2>/dev/null || echo "")
      if [ "$status" = "Charging" ]; then
        echo "󰂄 $cap%"
      else
        echo "󰁹 $cap%"
      fi
      exit 0
    done
  '';
in {
  options.zine.programs.hyprlock.fontScale = lib.mkOption {
    type = lib.types.float;
    default = 1.0;
    description = "hyprlock 字体缩放比例";
  };

  config = {
    catppuccin.hyprlock.useDefaultConfig = false;

    programs.hyprlock = {
      enable = true;

      settings = {
        general = {
          disable_loading_bar = true;
          hide_cursor = true;
          ignore_empty_input = true;
          grace = 0;
        };

        animations = {
          enabled = true;
          bezier = ["easeOutQuint, 0.23, 1, 0.32, 1"];
          animation = [
            "fadeIn, 1, 4, easeOutQuint"
            "fadeOut, 1, 3, easeOutQuint"
            "inputFieldDots, 1, 2, easeOutQuint"
          ];
        };

        background = [
          {
            monitor = "";
            path = "/home/zine/Pictures/Wallpapers/five_minutes_of_silence_by_hangmoon_db6hy8f.jpg";
            color = "$base";
            blur_passes = 3;
            blur_size = 7;
            noise = 0.0117;
            contrast = 0.9;
            brightness = 0.72;
            vibrancy = 0.17;
            vibrancy_darkness = 0.0;
          }
        ];

        label = [
          # 日期
          {
            monitor = "";
            text = ''cmd[update:43200000] date +"%A, %B %d"'';
            color = "$subtext1";
            font_size = scale 20;
            font_family = "Inter";
            position = "0, ${toString (scale 260)}";
            halign = "center";
            valign = "center";
          }
          # 时钟
          {
            monitor = "";
            text = "$TIME";
            color = "$text";
            font_size = scale 108;
            font_family = "Inter Bold";
            position = "0, ${toString (scale 170)}";
            halign = "center";
            valign = "center";
          }
          # 用户名
          {
            monitor = "";
            text = ''<span foreground="##$accentAlpha"></span>  $USER'';
            color = "$subtext1";
            font_size = scale 15;
            font_family = "Inter";
            position = "0, ${toString (scale (-15))}";
            halign = "center";
            valign = "center";
          }
          # 底部状态（键盘布局 + 电池）
          {
            monitor = "";
            text = ''cmd[update:30000] echo "󰌌 $LAYOUT  •  $(${batteryStatus})"'';
            color = "$subtext0";
            font_size = scale 13;
            font_family = "Maple Mono NF CN";
            position = "0, ${toString (scale 32)}";
            halign = "center";
            valign = "bottom";
          }
        ];

        input-field = [
          {
            monitor = "";
            size = "${toString (scale 320)}, ${toString (scale 48)}";
            rounding = 12;
            outline_thickness = 2;
            dots_size = 0.24;
            dots_spacing = 0.25;
            dots_center = true;
            outer_color = "$accent";
            inner_color = "rgba(363a4fcc)";
            font_color = "$text";
            fade_on_empty = false;
            placeholder_text = ''<span foreground="##$subtext0Alpha"><i>Enter password...</i></span>'';
            hide_input = false;
            check_color = "$accent";
            fail_color = "$red";
            capslock_color = "$yellow";
            fail_text = "<i>$FAIL <b>($ATTEMPTS)</b></i>";
            position = "0, ${toString (scale (-70))}";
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
            on-timeout = "${lockIfIdle}";
          }
          {
            timeout = 600;
            on-timeout = "umbriel msg dpms-off";
            on-resume = "umbriel msg dpms-on";
          }
        ];
      };
    };
  };
}
