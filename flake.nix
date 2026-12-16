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
        # flake 求值/构建的系统词表；checks.update-scripts 也读它，让"包能在
        # 哪些系统上更新"和 packages 输出用同一份列表。
        systemNames = [
          "x86_64-linux"
          "aarch64-darwin"
        ];
        customPackages = import ./lib/packages.nix {
          inherit inputs systemNames;
        };
      in {
        systems = systemNames;

        # CI 的单点构建目标（build.yml 的一条腿跑一次 nix-fast-build）：本系统的
        # 整机闭包、自定义包、checks 与 formatter 全在里面，比逐个 `nix build .#<host>`
        # 多覆盖 checks 与自定义包。`lint` 不进去：已在独立的 lint job 里构建过
        # （两条腿都再建一遍没收益）。
        # 开发环境也不在里面：devenv.nix 不属于 flake 输出（见文件末尾的 NOTE）。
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
          # 共享的 Nix daemon 设置：既作为 packages.nix-conf 供 `nix.conf` 分发，
          # 也作为 checks.nix-conf 的输入，让"求值通过但文件写坏"在 CI 里失败。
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
            # Host Inventory 的校验只有一处：lib/mkSystem.nix 的 mkHost（缺
            # platform / form / profile / facts.gpu 直接 throw）。这个 check 不做别
            # 的事，只逼那次求值发生，让缺字段在秒级的 lint job 里失败，而不是等
            # 某台机构建到一半。
            host-metadata = pkgs.runCommand "host-metadata" {
              metadata = builtins.deepSeq (pkgs.lib.mapAttrs mkHost hosts) "ok";
            } "touch $out";

            update-scripts =
              if customPackages.packagesWithoutUpdateScript != []
              then throw "包定义缺少 passthru.updateScript，CI 永远不会更新它们：${builtins.concatStringsSep ", " customPackages.packagesWithoutUpdateScript}（确属无上游可更新的包请加 passthru.noUpstream = true）"
              else pkgs.writeText "update-scripts.json" (builtins.toJSON customPackages.packageMatrix);

            # 生成的 nix.conf 只有被构建时才会暴露格式错误（字段名拼错、取值非法），
            # 求值期发现不了。`nix flake check` 与 lint job 都会构建这个 check。
            nix-conf =
              pkgs.runCommand "nix-conf" {}
              ''
                test -s ${nixConf}
                grep -q "^extra-substituters" ${nixConf}
                grep -q "^extra-trusted-public-keys" ${nixConf}
                grep -q "^extra-experimental-features" ${nixConf}
                touch $out
              '';

            # 防止修改 mihomo 配置时把 Tailscale 共存规则删掉（控制面直连 + MagicDNS 切分）。
            tailnet-coexistence =
              pkgs.runCommand "tailnet-coexistence" {}
              ''
                cfg=${./units/mihomo/config.yaml}
                grep -q 'hs\.zineyu\.cn' "$cfg"
                grep -q '+\.ts\.zineyu\.cn' "$cfg"
                grep -q '100\.100\.100\.100' "$cfg"
                grep -q '100\.64\.0\.0/10' "$cfg"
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
            # 只暴露当前系统能构建的包定义。nixpkgs 对 meta.platforms 不含当前系统的包在
            # 求 drvPath 时就 throw，而 `nix flake check` 会遍历每个
            # packages.<system>.<name>，所以不过滤会让仅 darwin 的包（squirrel）
            # 在 ubuntu runner 上把检查打红。
            // pkgs.lib.filterAttrs (
              _: pkg: pkgs.lib.meta.availableOn pkgs.stdenv.hostPlatform pkg
            )
            customPkgs;
        };

        # NOTE: 开发环境的唯一来源是 devenv.nix（见根 AGENTS.md）；此处不提供 devShells。

        flake = {
          inherit nixosConfigurations darwinConfigurations;
          inherit (customPackages) packageMatrix;
        };
      }
    );
}
