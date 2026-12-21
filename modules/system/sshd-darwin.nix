# nix-darwin 的 services.openssh 没有 settings 选项，仅提供 extraConfig
# （写入 /etc/ssh/sshd_config.d/100-nix-darwin.conf），因此与 NixOS 分开声明。
# Match 块不能放进 drop-in：macOS 的 sshd_config 若在开头 Include 该目录，Match
# 之后 Apple 自己的指令都会被吞进该块，sshd 启动即报错；因此 Darwin 只设全局
# 认证限制，不做网段限制（vpnOnly 只在 NixOS 侧提供）。
{...}: {
  config = {
    services.openssh = {
      enable = true;
      extraConfig = ''
        PasswordAuthentication no
        KbdInteractiveAuthentication no
        PermitRootLogin prohibit-password
      '';
    };
  };
}
