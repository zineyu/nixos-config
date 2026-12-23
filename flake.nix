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

    # 预构建的 nix-index 数据库（每周更新）：comma 与 command-not-found 都从这里取库。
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

    # pi 官方 flake（stable 分支）。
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
      inputs.nixpkgs.follows = "nixpkgs";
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
        lib = inputs.nixpkgs.lib;
        vars = import ./vars;
        extraLibs = import ./lib {inherit lib;};
        customPackages = import ./pkgs {inherit lib;};

        systemNames = [
          "x86_64-linux"
          "aarch64-darwin"
        ];

        mkNixos = name: system:
          lib.nixosSystem {
            inherit system;
            specialArgs = {
              inherit inputs vars extraLibs;
            };
            modules = [
              {networking.hostName = name;}
              ./hosts/${name}
            ];
          };

        mkDarwin = name: system:
          inputs.darwin.lib.darwinSystem {
            inherit system;
            specialArgs = {
              inherit inputs vars extraLibs;
            };
            modules = [
              {networking.hostName = name;}
              ./hosts/${name}
            ];
          };

        hostDefs = {
          tianxuan = {
            kind = "nixos";
            system = "x86_64-linux";
          };
          work-hp-laptop = {
            kind = "nixos";
            system = "x86_64-linux";
          };
          aliyun-01 = {
            kind = "nixos";
            system = "x86_64-linux";
          };
          macbook-air-01 = {
            kind = "darwin";
            system = "aarch64-darwin";
          };
        };

        nixosConfigurations =
          lib.mapAttrs (name: def: mkNixos name def.system)
          (lib.filterAttrs (_: def: def.kind == "nixos") hostDefs);

        darwinConfigurations =
          lib.mapAttrs (name: def: mkDarwin name def.system)
          (lib.filterAttrs (_: def: def.kind == "darwin") hostDefs);

        hostToplevels =
          lib.mapAttrs (
            name: def:
              if def.kind == "nixos"
              then nixosConfigurations.${name}.config.system.build.toplevel
              else darwinConfigurations.${name}.system
          )
          hostDefs;

        runnerFor = system:
          if lib.hasSuffix "darwin" system
          then "macos-latest"
          else "ubuntu-latest";

        ciMatrix = {
          hosts = {
            include =
              lib.mapAttrsToList (host: def: {
                inherit host;
                inherit (def) system;
                os = runnerFor def.system;
              })
              hostDefs;
          };
          systems = {
            include =
              map (system: {
                inherit system;
                os = runnerFor system;
              })
              systemNames;
          };
        };
      in {
        systems = systemNames;

        imports = [
          ({self, ...}: let
            pkgMatrix = customPackages.mkMatrix {
              selfPackages = self.packages;
              inherit systemNames;
            };
          in {
            flake = {
              inherit nixosConfigurations darwinConfigurations ciMatrix;
              inherit (pkgMatrix) packageMatrix;

              # CI 单点构建目标（build.yml）：本系统的整机闭包、自定义包、checks 与 formatter。
              cacheable = lib.genAttrs systemNames (
                system:
                  self.packages.${system}
                  // lib.mapAttrs' (name: drv: lib.nameValuePair "check-${name}" drv) (
                    builtins.removeAttrs self.checks.${system} ["lint"]
                  )
                  // {
                    formatter = self.formatter.${system};
                  }
              );
            };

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
              hostPackages = lib.filterAttrs (name: _: hostDefs.${name}.system == system) hostToplevels;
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
                update-scripts =
                  if pkgMatrix.packagesWithoutUpdateScript != []
                  then throw "包定义缺少 passthru.updateScript，CI 永远不会更新它们：${builtins.concatStringsSep ", " pkgMatrix.packagesWithoutUpdateScript}（确属无上游可更新的包请加 passthru.noUpstream = true）"
                  else pkgs.writeText "update-scripts.json" (builtins.toJSON pkgMatrix.packageMatrix);

                nix-conf =
                  pkgs.runCommand "nix-conf" {}
                  ''
                    test -s ${nixConf}
                    grep -q "^extra-substituters" ${nixConf}
                    grep -q "^extra-trusted-public-keys" ${nixConf}
                    grep -q "^extra-experimental-features" ${nixConf}
                    touch $out
                  '';

                # 防止修改 mihomo 配置时把 EasyTier 共存规则删掉（引导节点直连 + MagicDNS 切分）。
                easytier-coexistence =
                  pkgs.runCommand "easytier-coexistence" {}
                  ''
                    cfg=${./modules/shared/mihomo/config.yaml}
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
                      pkgs.python3
                    ];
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
                    python3 scripts/lint-skills.py --root modules/home/pi/extensions/pi-pstack/pstack/skills --flat
                    touch $out
                  '';
              };

              packages =
                hostPackages
                // {
                  nix-conf = nixConf;
                }
                // lib.filterAttrs (
                  _: pkg: lib.meta.availableOn pkgs.stdenv.hostPlatform pkg
                )
                customPkgs;
            };
          })
        ];
      }
    );
}
