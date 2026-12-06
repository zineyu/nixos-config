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
        # flake 求值/构建的系统词表；checks.update-scripts 也读它，让"配方能在
        # 哪些系统上更新"和 packages 输出用同一份列表。
        systemNames = [
          "x86_64-linux"
          "aarch64-darwin"
        ];
      in {
        systems = systemNames;

        # CI 的单点构建目标（build.yml 的一条腿跑一次 nix-fast-build）：本系统的
        # 整机闭包、自定义包、checks 与 formatter 全在里面，比逐个 `nix build .#<host>`
        # 多覆盖 checks 与自定义包。三个 check 不进去：deploy-rs 的两个包的是整机
        # 闭包的包装，lint 已在独立的 lint job 里构建过（两条腿都再建一遍没收益）。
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
                  "deploy-activate"
                  "deploy-schema"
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

          recipeFiles = builtins.listToAttrs (
            map (file: {
              name = builtins.baseNameOf (builtins.dirOf file);
              value = file;
            }) (builtins.filter (path: builtins.baseNameOf path == "package.nix") (
              pkgs.lib.concatMap pkgs.lib.filesystem.listFilesRecursive packageRoots
            ))
          );

          # 一个配方就是一条命令改一个文件，而 nix-update 用 builtins.currentSystem
          # 查 `packages.<system>.<name>`：runner 只能更新自己系统里的配方。因此每个
          # 配方按 systemNames 的顺序取第一个能构建它的系统，两条腿（update-pkgs.yml
          # 的 matrix）算出的归属必须一致，否则同一个文件会被两台 runner 同时改。
          # 为此这里用各系统自己的包集判断，而不是当前 runner 的包集。
          pkgsFor = pkgs.lib.genAttrs systemNames (systemName: import inputs.nixpkgs {system = systemName;});
          buildsOn = name: systemName: let
            systemPkgs = pkgsFor.${systemName};
          in
            pkgs.lib.meta.availableOn
            systemPkgs.stdenv.hostPlatform
            (systemPkgs.callPackage recipeFiles.${name} {});
          recipeSystem = name: let
            available = builtins.filter (buildsOn name) systemNames;
          in
            if available == []
            then null
            else builtins.head available;

          # 归属系统的包集里那个配方：平台分支的配方（dbx-desktop 的 darwin 分支不讲
          # updateScript）在另一个系统上看会得出不同结论，所以判断“能不能自动更新”
          # 统一用归属系统，两条腿的结论才一致。
          updatableRecipe = name: let
            systemName = recipeSystem name;
          in
            if systemName == null
            then customPkgs.${name}
            else pkgsFor.${systemName}.callPackage recipeFiles.${name} {};

          customPkgs = builtins.listToAttrs (
            map (name: {
              inherit name;
              value = pkgs.callPackage recipeFiles.${name} {};
            }) (pkgs.lib.attrNames recipeFiles)
          );

          updatableRecipeNames =
            builtins.filter (
              name: recipeSystem name != null && (updatableRecipe name) ? updateScript
            )
            (pkgs.lib.attrNames recipeFiles);

          recipesWithNoUpstreamSource = ["pi-fff"];
          recipesWithoutUpdateScript =
            builtins.filter (
              name:
                !(updatableRecipe name ? updateScript)
                && !(builtins.elem name recipesWithNoUpstreamSource)
            )
            (pkgs.lib.attrNames customPkgs);

          updatableRecipes =
            map (name: {
              inherit name;
              system = recipeSystem name;
            })
            updatableRecipeNames;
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
                else pkgs.writeText "update-scripts.json" (builtins.toJSON updatableRecipes);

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
            # 只暴露当前系统能构建的配方。nixpkgs 对 meta.platforms 不含当前系统的包在
            # 求 drvPath 时就 throw，而 `nix flake check` 会遍历每个
            # packages.<system>.<name>，所以不过滤会让仅 darwin 的配方（squirrel）
            # 在 ubuntu runner 上把检查打红。
            // pkgs.lib.filterAttrs (
              _: pkg: pkgs.lib.meta.availableOn pkgs.stdenv.hostPlatform pkg
            )
            customPkgs;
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
