{lib}: let
  runnerFor = systemName:
    if lib.hasSuffix "darwin" systemName
    then "macos-latest"
    else "ubuntu-latest";

  entries = builtins.listToAttrs (
    map (name: {
      inherit name;
      value = {
        file = ./. + "/${name}/package.nix";
        dir = "pkgs/${name}";
      };
    }) (
      builtins.filter (
        name:
          builtins.pathExists (./. + "/${name}/package.nix")
      ) (builtins.attrNames (builtins.readDir ./.))
    )
  );

  callAll = pkgs:
    lib.mapAttrs (_: entry: pkgs.callPackage entry.file {}) entries;

  # 直接从 perSystem 已求值的 self.packages 派生 CI 矩阵与 updateScript 覆盖校验，
  # 不再额外实例化一套 nixpkgs。
  mkMatrix = {
    selfPackages,
    systemNames,
  }: let
    packageInfo =
      lib.mapAttrs (name: entry: let
        supportedSystems =
          builtins.filter (systemName: selfPackages.${systemName} ? ${name}) systemNames;

        updatableSystems =
          builtins.filter (
            systemName: selfPackages.${systemName}.${name} ? updateScript
          )
          supportedSystems;

        noUpstream =
          builtins.any (
            systemName: selfPackages.${systemName}.${name}.passthru.noUpstream or false
          )
          supportedSystems;

        updateSystem =
          if updatableSystems == []
          then null
          else builtins.head updatableSystems;
      in {
        inherit (entry) dir;
        inherit supportedSystems updateSystem noUpstream;
      })
      entries;

    packagesWithoutUpdateScript =
      builtins.filter (
        name: let
          info = packageInfo.${name};
        in
          info.supportedSystems != [] && info.updateSystem == null && !info.noUpstream
      )
      (lib.attrNames packageInfo);

    updatableNames =
      builtins.filter (name: packageInfo.${name}.updateSystem != null)
      (lib.attrNames packageInfo);

    packageMatrix = {
      update =
        map (name: let
          info = packageInfo.${name};
        in {
          inherit name;
          inherit (info) dir;
          system = info.updateSystem;
          runner = runnerFor info.updateSystem;
        })
        updatableNames;

      verify =
        lib.concatMap (
          name: let
            info = packageInfo.${name};
          in
            map (systemName: {
              inherit name;
              inherit (info) dir;
              system = systemName;
              runner = runnerFor systemName;
            })
            info.supportedSystems
        )
        updatableNames;
    };
  in {
    inherit packageMatrix packagesWithoutUpdateScript;
  };
in {
  inherit entries callAll mkMatrix;
}
