{config, ...}: {
  # Headplane：headscale 的 Web 管理界面（节点/用户/API key/DNS 管理）。
  #
  # 暴露面：仅 tailnet 管理员节点可达。Headplane 仅监听回环 127.0.0.1:3000，
  # 经 Nginx 反代为 http://headplane.ts.zineyu.cn（含 Tailscale 网段 IP 白名单，
  # 防止公网伪造 Host 头访问；ACL 同时禁止手机等非管理节点访问 aliyun-01:80）。
  # tailnet 传输由 WireGuard 端到端加密，因此 HTTP 可接受（cookie_secure = false）。
  #
  # 登录方式：在浏览器中粘贴 headscale API key（建议存入 vaultwarden）：
  #   headscale apikeys create --expiration 8760h
  sops.secrets.headplane_cookie_secret = {
    # headplane 以 headscale 用户运行（见 nixpkgs 模块）。
    owner = config.services.headscale.user;
    group = config.services.headscale.group;
    mode = "0400";
    restartUnits = ["headplane.service"];
  };

  services.headplane = {
    enable = true;
    settings.server = {
      host = "127.0.0.1";
      port = 3000;
      cookie_secret_path = config.sops.secrets.headplane_cookie_secret.path;
      cookie_secure = false;
      # API key 登录的会话有效期（默认仅 1 天）。
      cookie_max_age = 2592000;
    };
    # headscale.url / config_path / public_url 默认值已从
    # services.headscale 的配置派生，无需显式设置。
  };

  services.nginx.virtualHosts."headplane.ts.zineyu.cn" = {
    # 仅允许 Tailscale 网段访问，阻断公网伪造 Host 头经 80 端口穿透。
    extraConfig = ''
      allow 100.64.0.0/10;
      allow fd7a:115c:a1e0::/48;
      deny all;
    '';
    locations."= /".return = "302 /admin";
    locations."/" = {
      proxyPass = "http://127.0.0.1:3000";
      proxyWebsockets = true;
    };
  };
}
