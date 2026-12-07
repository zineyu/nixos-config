{pkgs, ...}: let
  breezex-cursor = pkgs.callPackage ../../../units/breezex-cursor/package.nix {};
in {
  services.libinput.enable = true;

  # 登录界面：Noctalia Greeter 自带合成器，登录后启动 wayland-sessions 里选中的
  # 会话（本机只有 Umbriel）。它把配色与显示布局通过 polkit 同步成 sync.toml，
  # greeter.toml 里写的是管理员侧默认值，不会被登录界面改写。
  services.displayManager.noctalia-greeter = {
    enable = true;

    cursorTheme = {
      package = breezex-cursor;
      name = "BreezeX-Light";
    };

    # Noctalia 的「Sync Now」以 root 运行 apply helper，允许 zine 免密触发。
    passwordlessSyncUsers = ["zine"];

    settings = {
      session.default = "Umbriel";
      user.default = "zine";

      clock = {
        time_format = "{:%H:%M}";
        date_format = "%A, %x";
      };

      keyboard = {
        layout = "us";
        numlock = true;
      };

      cursor.size = 24;
      idle.timeout = 300;
    };
  };

  # Umbriel 是合成器，Noctalia 是它的 shell：合成器由会话启动（umbriel.service
  # 拉 umbriel-session.target），shell 作为 user 服务挂在同一个 target 上。
  programs.umbriel.enable = true;

  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;

    systemd = {
      enable = true;
      target = "umbriel-session.target";
    };
  };

  # portal 的 [preferred] 配置由 xdg-desktop-portal-umbriel 自带（default=umbriel;gtk），
  # programs.umbriel 已经把它装进 configPackages；这里只补上 gtk 后端（FileChooser 等）。
  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
  };
}
