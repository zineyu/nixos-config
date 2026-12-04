{
  description = "Home Manager configuration for zine";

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

    dms = {
      url = "github:AvengeMedia/DankMaterialShell/stable";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    dank-greeter = {
      url = "github:AvengeMedia/dank-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    aagl = {
      url = "github:ezKEa/aagl-gtk-on-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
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

    # pi 官方 flake（stable 分支），只取其中的 `packages.pi`。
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
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake {inherit inputs;} (
      let
        vars = import ./vars;
        hosts = import ./inventory.nix;
        inherit (import ./lib/mkSystem.nix {inherit inputs vars;}) mkSystem mkDarwinSystem mkHost;
        hostAxes = import ./lib/host-axes.nix;

        # 平台词表只在 lib/host-axes.nix 一处：这里读它的构建路径映射，
        # 不再自己比较 "nixos" / "wsl" / "darwin"。
        buildPath = host:
          hostAxes.buildSystem.${host.platform}
          or (throw "inventory 的 platform `${host.platform}` 没有构建路径（见 lib/host-axes.nix 的 buildSystem）");
        isNixosHost = host: buildPath host == "nixos";
        isDarwinHost = host: buildPath host == "darwin";

        nixosHosts = inputs.nixpkgs.lib.filterAttrs (_: isNixosHost) hosts;
        darwinHosts = inputs.nixpkgs.lib.filterAttrs (_: isDarwinHost) hosts;
        deployHosts = inputs.nixpkgs.lib.filterAttrs (_: host: host.deploy.enable or false) hosts;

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
      in {
        systems = [
          "x86_64-linux"
          "aarch64-darwin"
        ];
        perSystem = {
          pkgs,
          system,
          ...
        }: let
          # 自定义包配方在 `pkgs/<name>/package.nix`，attr 名 = 目录名，
          # 例如 pkgs/codegraph/package.nix → `codegraph`。
          # 暴露为 flake packages，供 nix-update（update-pkgs.yml）、包目录内的
          # update.sh（nix-update 依 meta.position 定位文件）与 `nix build .#<name>` 使用。
          # 唯一的例外是 pi 扩展 `pi-fff`：它的配方与 npm 源码树是同一个目录
          # （`src = ./.`），搬走会把源码和配方拆开，因此随源码留在扩展目录下。
          packageRoots = [
            ./pkgs
            ./programs/dev/pi/extensions
          ];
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

          customPkgs = builtins.listToAttrs (
            map
            (file: {
              name = builtins.baseNameOf (builtins.dirOf file);
              value = pkgs.callPackage file {};
            })
            (
              builtins.filter (path: builtins.baseNameOf path == "package.nix") (
                pkgs.lib.concatMap pkgs.lib.filesystem.listFilesRecursive packageRoots
              )
            )
          );

          updatableRecipeNames = pkgs.lib.attrNames (
            pkgs.lib.filterAttrs (_: pkg: pkg ? updateScript) customPkgs
          );

          recipesWithNoUpstreamSource = ["pi-fff"];
          recipesWithoutUpdateScript =
            builtins.filter (
              name:
                !(customPkgs.${name} ? updateScript)
                && !(builtins.elem name recipesWithNoUpstreamSource)
            )
            (pkgs.lib.attrNames customPkgs);
        in {
          # `nix run .#deploy -- .#<hostname>` 调用 deploy-rs CLI，
          # 读取顶层 `deploy` 输出中的节点定义进行远程部署
          apps.deploy = {
            type = "app";
            program = pkgs.lib.getExe inputs.deploy-rs.packages.${system}.deploy-rs;
            meta.description = "Deploy remote hosts via deploy-rs";
          };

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
                    \( -path ./.git -o -path ./.jj -o -path ./result \) -prune \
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

          # deploy-rs 的 deploy output 不是标准 flake output，nix flake check 无法
          # 识别；将其 deployChecks 合并进 checks，让 deploy profile 在 CI 中得到验证。
          # activation path 固定为 x86_64-linux，因此仅在该系统上生成 checks。
          checks =
            pkgs.lib.optionalAttrs (system == "x86_64-linux") (
              inputs.deploy-rs.lib.${system}.deployChecks inputs.self.deploy
            )
            // {
              # Host Inventory 的校验只有一处：lib/mkSystem.nix 的 mkHost（缺
              # platform / form / profile / facts.gpu 直接 throw）。这个 check 不做别
              # 的事，只逼那次求值发生，让缺字段在秒级的 lint job 里失败，而不是等
              # 某台机构建到一半。
              host-metadata = pkgs.runCommand "host-metadata" {
                metadata = builtins.deepSeq (pkgs.lib.mapAttrs mkHost hosts) "ok";
              } "touch $out";

              update-scripts =
                if recipesWithoutUpdateScript != []
                then throw "配方缺少 passthru.updateScript，CI 永远不会更新它们：${builtins.concatStringsSep ", " recipesWithoutUpdateScript}（确属无上游可更新的配方请加进 recipesWithNoUpstreamSource）"
                else pkgs.writeText "update-scripts.json" (builtins.toJSON updatableRecipeNames);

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
                  python3 scripts/lint-skills.py --root programs/dev/pi/extensions/pi-pstack/pstack/skills --flat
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
            // customPkgs;
        };

        # NOTE: 开发环境的唯一来源是 devenv.nix（见根 AGENTS.md）；此处不提供 devShells。

        flake = {
          inherit nixosConfigurations darwinConfigurations;

          # 由 host inventory 中 deploy.enable = true 的条目生成 deploy-rs nodes，
          # 新增远程主机只需在 inventory.nix 中补充 deploy 元数据。
          deploy.nodes =
            inputs.nixpkgs.lib.mapAttrs (hostname: host: {
              inherit (host.deploy) hostname sshUser;
              profiles.system = {
                user = "root";
                fastConnection = true;
                path =
                  inputs.deploy-rs.lib.${host.system}.activate.nixos
                  inputs.self.nixosConfigurations.${hostname};
              };
            })
            deployHosts;
        };
      }
    );
}
