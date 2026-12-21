{
  extraLibs,
  pkgs,
  ...
}: {
  # mpv 的桌面集成只在有图形会话的 Linux 机上成立。
  config = {
    # uosc 自绘界面并用自己的配色，catppuccin 的 osc 主题无效，
    # 关掉可少一行指向外部主题文件的 include。
    catppuccin.mpv.enable = false;

    programs.mpv = {
      enable = true;

      # uosc 取代内置 OSC，thumbfast 为进度条缩略图提供帧。
      scripts = with pkgs.mpvScripts; [
        thumbfast
        uosc
      ];

      config = {
        # 默认走 AMD APU 硬解；用 NVIDIA 时见 nvidia profile。
        vo = "gpu-next";
        hwdec = "auto";
        ao = "pipewire,pulse";
        volume-max = 150;

        # 窗口初始占半屏，不画自己的边框，等比交给内嵌 letterbox。
        geometry = "50%";
        border = false;
        keepaspect-window = false;

        sub-font = "Noto Sans CJK SC";
        sub-font-size = 42;
        sub-border-size = 2.0;
        sub-shadow-offset = 0;
        sub-margin-y = 30;
        sub-auto = "fuzzy";
        slang = "chi,zho,zh,eng,en";
        alang = "jpn,ja,chi,zho,eng,en";
        audio-file-auto = "fuzzy";

        # 网络流缓存，配合已装的 yt-dlp。
        cache = true;
        demuxer-max-bytes = "512MiB";
        demuxer-max-back-bytes = "128MiB";
        ytdl-format = "bv*+ba/b";

        save-position-on-quit = true;

        screenshot-format = "png";
        screenshot-directory = "~/Pictures";
      };

      profiles.nvidia = {
        profile-desc = "NVIDIA PRIME offload：prime-run mpv --profile=nvidia";
        hwdec = "nvdec-copy";
      };

      bindings = {
        SPACE = "cycle pause";
        MBTN_BACK = "playlist-prev";
        MBTN_FORWARD = "playlist-next";
      };

      scriptOpts = {
        # catppuccin macchiato 色板，与系统其余部分一致。
        uosc.color = "foreground=cad3f5,background=24273a,foreground_text=24273a,background_text=cad3f5,curtain=181926,window_border=181926,success=a6da95,error=ed8796,match=8aadf4,heatmap=8aadf4";
        thumbfast.max_height = 400;
        thumbfast.max_width = 400;
      };
    };

    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "mpv.desktop";
      types = [
        "video/mp4"
        "video/x-matroska"
        "video/webm"
        "video/quicktime"
        "video/mpeg"
      ];
    };
  };
}
