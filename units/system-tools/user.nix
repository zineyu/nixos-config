# 系统与硬件状态：进程与资源（btop）、GPU（nvtop）、磁盘占用（ncdu）、
# 开机信息（fastfetch）。
{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      btop
      fastfetch
      kondo
      lnav
      ncdu
      nvtop
    ];
  };
}
