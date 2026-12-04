# Noctalia：Umbriel 的桌面 shell（顶栏、启动器、剪贴板、通知、锁屏、OSD）。
#
# shell 进程由 modules/nixos/desktop/desktop.nix 的 programs.noctalia.systemd 作为
# systemd user 服务启动，这里只负责用户级配置与包。
{...}: {
  programs.noctalia = {
    enable = true;
    settings = import ./noctalia/config.nix;

    # checkConfig 会在构建期跑 `noctalia config validate`，配置写错就不会进代。
    checkConfig = true;
  };
}
