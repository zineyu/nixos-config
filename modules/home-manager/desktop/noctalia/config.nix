# Noctalia 的声明式配置（生成 ~/.config/noctalia/config.toml）。
#
# 界面上改的设置在运行期写到 ~/.local/state/noctalia/settings.toml，并且覆盖这里的值；
# 这个文件保存的是"当前已经调好的一套默认值"，让新会话从它开始。
# 选项参考见 https://docs.noctalia.dev/noctalia/configuration/
{
  # 剪贴板：历史由 Noctalia 自己记录（ext-data-control），不再用 cliphist。
  shell = {
    time_format = "{:%H:%M}";
    date_format = "%A, %x";
    font_family = "Noto Sans CJK SC";
    password_style = "random";
    clipboard_enabled = true;
    clipboard_keep_from_closed_apps = true;
    clipboard_auto_paste = "auto";

    # 在 Umbriel 的概览里直接打字就打开启动器。
    umbriel_overview_type_to_launch_enabled = true;

    # 原来由 niri-flake 提供的 polkit 认证代理；现在交给 Noctalia 自己。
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

    # 壁纸/配色变化后自动同步给登录界面。
    greeter_sync.auto_sync = true;

    screenshot = {
      annotate = true;
      confirm_region = true;
    };
  };

  # 配色从壁纸生成（对应原来 DMS 的 matugen tonal-spot 动态主题），并把结果写成
  # Umbriel 的 noctalia.toml：合成器的边框、概览、标签栏颜色跟着壁纸变。
  # mode = auto 按 [location] 的日出日落切换明暗。
  theme = {
    mode = "auto";
    source = "wallpaper";
    wallpaper_scheme = "m3-tonal-spot";
    community_palette = "Tokyo Night Storm";

    templates.builtin_ids = ["umbriel"];
  };

  wallpaper = {
    enabled = true;
    fill_mode = "crop";
    directory = "/home/zine/Pictures/Wallpapers";

    default.path = "/home/zine/Pictures/Wallpapers/five_minutes_of_silence_by_hangmoon_db6hy8f.jpg";

    # 内屏单独指定一张；外接显示器没有对应条目，用 default。
    monitors."eDP-2".path = "/home/zine/Pictures/Wallpapers/five_minutes_of_silence_by_hangmoon_db6hy8f.jpg";
  };

  # 顶栏：布局对齐原 DMS 顶栏（启动器 / 工作区 / 活动窗口 + 时钟 + 状态区）。
  bar.main = {
    position = "top";
    thickness = 34;
    background_opacity = 1.0;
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
    enabled = true;
    lock_before_suspend = true;
    blurred_desktop = false;
    tint_intensity = 0.27;
  };

  # 锁屏上用 Noctalia 的登录框 + 时钟两个部件；位置是在设置里拖出来的，单位是
  # eDP-2 的逻辑像素。
  lockscreen_widgets = {
    enabled = true;
    widget_order = [
      "lockscreen-login-box@eDP-2"
      "lockscreen-widget-0000000000000001"
    ];

    grid = {
      cell_size = 16;
      major_interval = 4;
      visible = true;
    };

    widget."lockscreen-login-box@eDP-2" = {
      type = "login_box";
      output = "eDP-2";
      cx = 853.5;
      cy = 514.0;
      box_width = 400.0;
      box_height = 70.0;
      placement_width = 1706.0;
      placement_height = 960.0;
      rotation = 0.0;

      settings = {
        background_color = "surface_container";
        background_opacity = 0.88;
        background_radius = 12.0;
        input_opacity = 1.0;
        input_radius = 6.0;
        layout = "compact";
        center_password_text = false;
        show_caps_lock = true;
        show_keyboard_layout = true;
        show_login_button = false;
        show_media = true;
        show_media_controls = true;
        show_password_reveal = true;
        show_session_buttons = true;
        show_unlock_hint = true;
        show_weather = true;
      };
    };

    widget."lockscreen-widget-0000000000000001" = {
      type = "clock";
      output = "eDP-2";
      cx = 853.5;
      cy = 208.0;
      box_width = 320.0;
      box_height = 112.0;
      placement_width = 1706.0;
      placement_height = 960.0;
      rotation = 0.0;

      settings = {
        background = false;
        background_opacity = 0.0;
        color = "on_hover";
        shadow = false;
      };
    };
  };

  idle.behavior = {
    lock = {
      enabled = true;
      timeout = 300;
      action = "lock";
    };
    screen-off = {
      enabled = true;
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

  # auto 的主题模式靠这里的坐标算日出日落。
  location.auto_locate = true;
}
