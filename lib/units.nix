{...}: {
  # unit 是「单个程序、驱动或服务」，一个目录一份，文件名是它落在哪一层
  # （user.nix / system.nix / darwin.nix / package.nix）。
  #
  # 机器文件里的列表决定启用哪些：列出即启用，文件不存在就跳过。这里不做扫描，
  # 所以一个 unit 不会因为放在目录里就自动生效。
  unitModules = dir: names: suffix: let
    candidates = map (name: dir + "/${name}/${suffix}") names;
  in
    builtins.filter builtins.pathExists candidates;
}
