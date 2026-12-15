{
  inputs,
  systemNames,
  packageRoots ? [../units],
}: let
  lib = inputs.nixpkgs.lib;

  runnerFor = systemName:
    if lib.hasSuffix "darwin" systemName
    then "macos-latest"
    else "ubuntu-latest";

  recipeEntries = builtins.listToAttrs (
    map (file: let
      dirPath = builtins.dirOf file;
      name = builtins.baseNameOf dirPath;
    in {
      inherit name;
      value = {
        inherit file;
        dir = "units/${name}";
      };
    }) (builtins.filter (path: builtins.baseNameOf path == "package.nix") (
      lib.concatMap lib.filesystem.listFilesRecursive packageRoots
    ))
  );

  pkgsFor = lib.genAttrs systemNames (systemName: import inputs.nixpkgs {system = systemName;});

  recipesBySystem = lib.genAttrs systemNames (
    systemName:
      lib.mapAttrs (_: entry: pkgsFor.${systemName}.callPackage entry.file {}) recipeEntries
  );

  recipeInfo =
    lib.mapAttrs (name: entry: let
      supportedSystems =
        builtins.filter (
          systemName:
            lib.meta.availableOn
            pkgsFor.${systemName}.stdenv.hostPlatform
            recipesBySystem.${systemName}.${name}
        )
        systemNames;

      updatableSystems =
        builtins.filter (
          systemName: recipesBySystem.${systemName}.${name} ? updateScript
        )
        supportedSystems;

      noUpstream =
        builtins.any (
          systemName: recipesBySystem.${systemName}.${name}.passthru.noUpstream or false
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
    recipeEntries;

  recipesWithoutUpdateScript =
    builtins.filter (
      name: let
        info = recipeInfo.${name};
      in
        info.supportedSystems != [] && info.updateSystem == null && !info.noUpstream
    )
    (lib.attrNames recipeInfo);

  updatableNames =
    builtins.filter (name: recipeInfo.${name}.updateSystem != null)
    (lib.attrNames recipeInfo);

  recipeMatrix = {
    update =
      map (name: let
        info = recipeInfo.${name};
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
          info = recipeInfo.${name};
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
  inherit recipeMatrix recipesWithoutUpdateScript;

  callAll = pkgs:
    lib.mapAttrs (_: entry: pkgs.callPackage entry.file {}) recipeEntries;
}
