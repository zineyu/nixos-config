{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      aria2
      ffmpeg
      yt-dlp
    ];
  };
}
