# LocalSend 局域网发现与传输端口（TCP/UDP 53317）。
# 软件本体由 ./user.nix 安装，这里只负责 NixOS 防火墙放行。
{
  networking.firewall = {
    allowedTCPPorts = [53317];
    allowedUDPPorts = [53317];
  };
}
