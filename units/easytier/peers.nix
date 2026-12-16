# EasyTier 虚拟网络公共常量（DHCP + MagicDNS）。
#
# 动态分配 IPv4（默认网段 10.126.126.0/24），节点间全互信不隔离，
# 通过 MagicDNS（100.100.100.101）以 <hostname>.et.net 域名互访。
{
  cidr = "10.126.126.0/24";
  port = 11010;
  interfaceName = "easytier0";
  magicDnsIp = "100.100.100.101";
  magicDnsDomain = "et.net";
}
