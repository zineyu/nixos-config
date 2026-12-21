{
  description = "NixOS, nix-darwin, and Home Manager configuration for zine";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixos-wsl.url = "github:nix-community/NixOS-WSL/main";
    nixos-wsl.inputs.nixpkgs.follows = "nixpkgs";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    aagl = {
      url = "github:ezKEa/aagl-gtk-on-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        # IMPORTANT: To ensure compatibility with the latest Firefox version, use nixpkgs-unstable.
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    llm-agents-nix = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pi = {
      url = "github:earendil-works/pi/stable";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixpak = {
      url = "github:nixpak/nixpak";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
    };

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake {inherit inputs;} (
      let
        vars = import ./vars;
        hosts = import ./inventory.nix;
        inherit (import ./lib/mkSystem.nix {inherit inputs vars;}) mkSystem mkDarwinSystem mkHost;

        isNixosHost = host: builtins.elem host.platform ["nixos" "wsl"];
        isDarwinHost = host: host.platform == "darwin";

        nixosHosts = inputs.nixpkgs.lib.filterAttrs (_: isNixosHost) hosts;
        darwinHosts = inputs.nixpkgs.lib.filterAttrs (_: isDarwinHost) hosts;

        nixosConfigurations = inputs.nixpkgs.lib.mapAttrs mkSystem nixosHosts;
        darwinConfigurations = inputs.nixpkgs.lib.mapAttrs mkDarwinSystem darwinHosts;
        hostSystems =
          inputs.nixpkgs.lib.mapAttrs (
            hostname: host:
              if isNixosHost host
              then nixosConfigurations.${hostname}.config.system.build.toplevel
              else if isDarwinHost host
              then darwinConfigurations.${hostname}.system
              else throw "Unsupported host platform '${host.platform}' for '${hostname}'"
          )
          hosts;
        systemNames = [
          "x86_64-linux"
          "aarch64-darwin"
        ];
        customPackages = import ./lib/packages.nix {
          inherit inputs systemNames;
        };
      in {
        systems = systemNames;

        imports = [
          ({self, ...}: {
            flake.cacheable = inputs.nixpkgs.lib.genAttrs systemNames (system: let
              lib = inputs.nixpkgs.lib;
            in
              self.packages.${system}
              // lib.mapAttrs' (name: drv: lib.nameValuePair "check-${name}" drv) (
                builtins.removeAttrs self.checks.${system} [
                  "lint"
                ]
              )
              // {
                formatter = self.formatter.${system};
              });
          })
        ];

        perSystem = {
          pkgs,
          system,
          ...
        }: let
          nixConf = let
            shared = import ./lib/nix-settings.nix;
          in
            (pkgs.formats.nixConf {
              package = pkgs.nix;
              version = pkgs.nix.version;
              checkConfig = false;
            }).generate
            "nix.custom.conf"
            {
              extra-substituters = shared.substituters;
              extra-trusted-public-keys = shared.trusted-public-keys;
              extra-experimental-features = shared.experimental-features;
            };

          customPkgs = customPackages.callAll pkgs;
        in {
          formatter = pkgs.writeShellApplication {
            name = "alejandra-tree";
            runtimeInputs = [
              pkgs.findutils
              pkgs.alejandra
            ];
            text = ''
              if [ "$#" -eq 0 ]; then
                mapfile -d "" files < <(
                  find . \
                    \( -path ./.git -o -path ./.jj -o -path ./.devenv -o -path ./.direnv -o -path ./result \) -prune \
                    -o -type f -name '*.nix' -print0
                )
                if [ "''${#files[@]}" -gt 0 ]; then
                  alejandra "''${files[@]}"
                fi
              else
                alejandra "$@"
              fi
            '';
          };

          checks = {
            host-metadata = pkgs.runCommand "host-metadata" {
              metadata = builtins.deepSeq (pkgs.lib.mapAttrs mkHost hosts) "ok";
            } "touch $out";

            update-scripts =
              if customPackages.packagesWithoutUpdateScript != []
              then throw "包定义缺少 passthru.updateScript，CI 永远不会更新它们：${builtins.concatStringsSep ", " customPackages.packagesWithoutUpdateScript}（确属无上游可更新的包请加 passthru.noUpstream = true）"
              else pkgs.writeText "update-scripts.json" (builtins.toJSON customPackages.packageMatrix);

            nix-conf =
              pkgs.runCommand "nix-conf" {}
              ''
                test -s ${nixConf}
                grep -q "^extra-substituters" ${nixConf}
                grep -q "^extra-trusted-public-keys" ${nixConf}
                grep -q "^extra-experimental-features" ${nixConf}
                touch $out
              '';

            easytier-coexistence =
              pkgs.runCommand "easytier-coexistence" {}
              ''
                cfg=${./units/mihomo/config.yaml}
                grep -q 'et\.zineyu\.cn' "$cfg"
                grep -q '+\.et\.net' "$cfg"
                grep -q '100\.100\.100\.101' "$cfg"
                grep -q '10\.126\.126\.0/24' "$cfg"
                touch $out
              '';

            lint =
              pkgs.runCommand "lint"
              {
                nativeBuildInputs = [
                  pkgs.alejandra
                  pkgs.deadnix
                  pkgs.statix
                  (pkgs.python3.withPackages (ps: [ps.tree-sitter]))
                ];
                NIX_TREE_SITTER_NIX = "${pkgs.tree-sitter.withPlugins (ps: [ps.tree-sitter-nix])}/nix.so";
              }
              ''
                cd ${inputs.self}
                echo "Checking Nix formatting..."
                find . -type f -name '*.nix' -print0 | xargs -0 alejandra --check
                echo "Checking for dead Nix code..."
                deadnix --fail .
                echo "Running statix..."
                statix check .
                echo "Linting the vendored pstack skills..."
                python3 scripts/lint-skills.py --root units/pi/extensions/pi-pstack/pstack/skills --flat
                echo "Testing the structure lint..."
                python3 scripts/test-lint-structure.py
                echo "Linting difference axes..."
                python3 scripts/lint-structure.py
                touch $out
              '';
          };

          packages =
            pkgs.lib.filterAttrs (hostname: _: hosts.${hostname}.system == system) hostSystems
            // {
              nix-conf = nixConf;
            }
            // pkgs.lib.filterAttrs (
              _: pkg: pkgs.lib.meta.availableOn pkgs.stdenv.hostPlatform pkg
            )
            customPkgs;
        };

        flake = {
          inherit nixosConfigurations darwinConfigurations;
          inherit (customPackages) packageMatrix;
        };
      }
    );
}
