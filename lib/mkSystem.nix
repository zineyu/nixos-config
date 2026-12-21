{
  inputs,
  vars,
}: let
  lib = inputs.nixpkgs.lib;
  extraLibs = import ../lib {inherit lib;};

  unitFiles = hostname: suffix: let
    file = ../hosts/${hostname}/units.nix;
  in
    extraLibs.unitModules ../units (
      if builtins.pathExists file
      then import file
      else []
    )
    suffix;

  hostFiles = hostname: let
    dir = ../hosts/${hostname};
  in
    [(dir + "/system.nix")]
    ++ lib.optional (builtins.pathExists (dir + "/hardware.nix")) (dir + "/hardware.nix");

  envFiles = hostname: layer: let
    file = ../hosts/${hostname}/envs.nix;
  in
    extraLibs.unitModules ../env (
      if builtins.pathExists file
      then import file
      else []
    )
    "${layer}/default.nix";

  mkHost = hostname: host: let
    inventoryFacts = host.facts or (throw "host `${hostname}`: inventory 缺少 facts 段（facts.gpu 必填）");
    platformValue =
      host.platform or (throw "host `${hostname}`: inventory 缺少 platform（nixos / wsl / darwin）");
    validPlatforms = ["nixos" "wsl" "darwin"];
  in {
    name = hostname;
    inherit (host) system;
    facts =
      if inventoryFacts ? gpu
      then inventoryFacts
      else throw "host `${hostname}`: inventory 缺少 facts.gpu";
    userEnvironment = host.userEnvironment or false;
    homeStateVersion = host.homeStateVersion or "26.05";

    platform =
      if !(builtins.elem platformValue validPlatforms)
      then throw "host `${hostname}`: platform = \"${platformValue}\" 不在 ${builtins.toJSON validPlatforms} 内"
      else {
        name = platformValue;
        nixos = platformValue == "nixos";
        wsl = platformValue == "wsl";
        darwin = platformValue == "darwin";
        linux = builtins.elem platformValue ["nixos" "wsl"];
      };
  };

  mkHomeManagerModule = hostname: host: let
    fullHost = mkHost hostname host;
    knobsFile = ../hosts/${hostname}/knobs.nix;
  in {
    home-manager.useGlobalPkgs = true;
    home-manager.useUserPackages = true;
    home-manager.backupFileExtension = "backup";
    home-manager.extraSpecialArgs = {
      inherit inputs vars extraLibs;
      inherit hostname;
      inherit (fullHost) homeStateVersion;
      host = fullHost;
    };
    home-manager.sharedModules =
      [
        inputs.sops-nix.homeManagerModules.sops
        ../env/base/home
      ]
      ++ envFiles hostname "home"
      ++ unitFiles hostname "user.nix";

    home-manager.users = lib.mkIf fullHost.userEnvironment {
      zine =
        if builtins.pathExists knobsFile
        then import knobsFile
        else {};
    };
  };
in {
  inherit mkHost;

  mkSystem = hostname: host:
    inputs.nixpkgs.lib.nixosSystem {
      inherit (host) system;
      specialArgs = {
        inherit
          inputs
          vars
          extraLibs
          hostname
          ;
        host = mkHost hostname host;
      };
      modules =
        [
          inputs.home-manager.nixosModules.home-manager
          inputs.sops-nix.nixosModules.sops
          (mkHomeManagerModule hostname host)
          {networking.hostName = hostname;}
          ../env/base/nixos
        ]
        ++ hostFiles hostname
        ++ envFiles hostname "system"
        ++ unitFiles hostname "system.nix";
    };

  mkDarwinSystem = hostname: host:
    inputs.darwin.lib.darwinSystem {
      inherit (host) system;
      specialArgs = {
        inherit
          inputs
          vars
          extraLibs
          hostname
          ;
        host = mkHost hostname host;
      };
      modules =
        [
          inputs.nix-homebrew.darwinModules.nix-homebrew
          inputs.sops-nix.darwinModules.sops
          inputs.home-manager.darwinModules.home-manager
          (mkHomeManagerModule hostname host)
          {networking.hostName = hostname;}
          ../env/base/darwin
        ]
        ++ hostFiles hostname
        ++ unitFiles hostname "darwin.nix";
    };
}
