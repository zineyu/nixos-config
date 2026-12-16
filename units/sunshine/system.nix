# Sunshine 游戏串流服务端（Moonlight 主机端）。
#
# 启用系统的 uinput、udev 规则、Avahi 服务发现与 user systemd 服务；
# 开启 capSysAdmin 以支持 DRM/KMS 屏幕捕获，不写死 settings/applications，
# 保留通过 Web UI（https://localhost:47990）配置与配对的能力。
{
  services.sunshine = {
    enable = true;
    capSysAdmin = true;
    # 桌面防火墙已在 env/desktop/system/networking.nix 中整体禁用，无需再开 openFirewall。
  };
}
