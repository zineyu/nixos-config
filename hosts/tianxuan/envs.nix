# 这台机器启用的子系统：列出即启用。
#
# 每个名字对应 env/<name>/system/default.nix（NixOS）与 env/<name>/home/default.nix
# （Home Manager），存在哪个就导入哪个。基线 env/base 不在这里，它由三个入口广播。
[
  "desktop"
]
