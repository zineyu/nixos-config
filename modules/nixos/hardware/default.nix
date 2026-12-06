# 硬件相关模块：驱动、内核模块。整棵树不设 gate——硬件不同是事实不是偏好，
# 每个叶子读 host.facts 决定自己是否生效（见 nvidia.nix）。
{extraLibs, ...}: {
  imports = extraLibs.scanPaths ./.;
}
