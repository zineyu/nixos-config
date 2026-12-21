{...}: {
  unitModules = dir: names: suffix: let
    candidates = map (name: dir + "/${name}/${suffix}") names;
  in
    builtins.filter builtins.pathExists candidates;
}
