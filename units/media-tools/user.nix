# 媒体下载与处理：下载（yt-dlp/aria2）、音视频转码与剪辑（ffmpeg）。
{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      aria2
      ffmpeg
      yt-dlp
    ];
  };
}
