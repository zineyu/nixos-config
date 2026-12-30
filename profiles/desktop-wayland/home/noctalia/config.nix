{
  shell = {
    time_format = "{:%H:%M}";
    date_format = "%A, %x";
    font_family = "Inter";
    password_style = "random";
    clipboard_enabled = true;
    clipboard_keep_from_closed_apps = true;
    clipboard_auto_paste = "auto";

    umbriel_overview_type_to_launch_enabled = true;

    polkit_agent = true;

    panel = {
      transparency_mode = "glass";
      borders = true;
      launcher_placement = "floating";
      clipboard_placement = "floating";
      control_center_placement = "attached";
      wallpaper_placement = "attached";
      session_placement = "attached";
    };

    launcher = {
      layout = "full";
      width = 770;
      default_view = "recent";
      track_usage = true;
      sort_by_usage = true;
    };

    window_switcher.style = "carousel";

    screenshot = {
      annotate = true;
      confirm_region = true;
    };
  };

  theme = {
    templates.builtin_ids = ["umbriel"];
  };

  wallpaper = {
    enabled = true;
    fill_mode = "crop";
    directory = "/home/zine/Pictures/Wallpapers";

    default.path = "${../../wallpaper.jpg}";
  };

  bar.main = {
    position = "top";
    thickness = 34;
    background_opacity = 0.8;
    font_scale = 0.95;
    margin_ends = "0%";
    concave_edge_corners = false;

    start = [
      "launcher"
      "workspaces"
      "active_window"
    ];
    center = [
      "media"
      "clock"
    ];
    end = [
      "tray"
      "clipboard"
      "notifications"
      "caffeine"
      "battery"
      "network"
      "bluetooth"
      "volume"
      "control-center"
    ];
  };

  battery.warning_threshold = 30;

  widget.media.hide_when_no_media = true;

  lockscreen = {
    enabled = false;
    lock_before_suspend = false;
  };

  lockscreen_widgets.enabled = false;

  idle.behavior = {
    lock = {
      enabled = false;
      timeout = 300;
      action = "lock";
    };
    screen-off = {
      enabled = false;
      timeout = 600;
      action = "screen_off";
    };
  };

  notification = {
    enable_daemon = true;
    group_by_app = true;
    follow_focused_output = true;
  };

  osd = {
    position = "top_right";
    hide_delay_ms = 1400;
  };

  system.monitor.enabled = true;

  weather = {
    enabled = false;
    unit = "celsius";
  };

  location.auto_locate = true;
}
