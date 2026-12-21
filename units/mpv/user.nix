{
  extraLibs,
  pkgs,
  ...
}: {
  config = {
    catppuccin.mpv.enable = false;

    programs.mpv = {
      enable = true;

      scripts = with pkgs.mpvScripts; [
        thumbfast
        uosc
      ];

      config = {
        vo = "gpu-next";
        hwdec = "auto";
        ao = "pipewire,pulse";
        volume-max = 150;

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
