{
  inputs,
  vars,
}: let
  lib = inputs.nixpkgs.lib;
  extraLibs = import ../lib {inherit lib;};
  hostAxes = import ../lib/host-axes.nix;

  # 启用哪些 unit 由机器文件决定，列出即启用：hosts/<hostname>/units.nix 是一个
  # 名称列表，这里按名字取它在本层存在的文件（user.nix / system.nix / darwin.nix）。
  # 放在 units/ 目录里但没被任何机器列出的 unit 不会生效。
  unitFiles = hostname: suffix: let
    file = ../hosts/${hostname}/units.nix;
  in
    extraLibs.unitModules ../units (
      if builtins.pathExists file
      then import file
      else []
    )
    suffix;

  # 主机目录只放元数据表达不了的东西：system.nix 必有，hardware.nix 只有
  # nixos-generate-config 生成过的主机才有。
  hostFiles = hostname: let
    dir = ../hosts/${hostname};
  in
    [(dir + "/system.nix")]
    ++ lib.optional (builtins.pathExists (dir + "/hardware.nix")) (dir + "/hardware.nix");

  # 子系统（desktop / server / wsl）同样列出即启用：hosts/<hostname>/envs.nix 是一个
  # 名称列表，按 env/<name>/<layer>/default.nix 取文件。基线（env/base）不在列表里，
  # 由 mkSystem / mkDarwinSystem / mkHomeManagerModule 直接广播。
  envFiles = hostname: layer: let
    file = ../hosts/${hostname}/envs.nix;
  in
    extraLibs.unitModules ../env (
      if builtins.pathExists file
      then import file
      else []
    )
    "${layer}/default.nix";

  # Host Inventory 的条目 → 注入每个模块的 host metadata。
  #
  # Host Metadata 有四个视图，职责正交：
  #   platform —— 值的字符串 + 布尔：nixos / wsl / darwin（linux 为 nixos ∪ wsl）。
  #   form     —— 值的字符串 + 布尔：vm / pc / server。
  #   profile  —— 值的字符串 + 布尔：work / personal。
  #   facts    —— 值，回答"这台机的硬件是什么"；`facts.gpu` 由 inventory 必填。
  #
  # 装什么软件不在这四个视图里：它由 hosts/<hostname>/units.nix 与 envs.nix 列出，
  # 见 lib/mkSystem.nix 的 unitFiles / envFiles。
  mkHost = hostname: host: let
    inventoryFacts = host.facts or (throw "host `${hostname}`: inventory 缺少 facts 段（facts.gpu 必填）");
    platformValue =
      host.platform or (throw "host `${hostname}`: inventory 缺少 platform（nixos / wsl / darwin）");
    formValue = host.form or (throw "host `${hostname}`: inventory 缺少 form（vm / pc / server）");
    profileValue = host.profile or (throw "host `${hostname}`: inventory 缺少 profile（work / personal）");
  in {
    name = hostname;
    inherit (host) system;
    # facts.gpu 必填，缺失在求值期 throw（checks.host-metadata 逼那次求值）。
    facts =
      if inventoryFacts ? gpu
      then inventoryFacts
      else throw "host `${hostname}`: inventory 缺少 facts.gpu";
    userEnvironment = host.userEnvironment or false;
    homeStateVersion = host.homeStateVersion or "26.05";

    # 三条轴都投影成“name + 全词表布尔”。模块写 host.form.pc，不写
    # host.form.name == "pc"：布尔拼错会在求值期报 attribute missing。
    platform = hostAxes.platform platformValue;
    form = hostAxes.form formValue;
    profile = hostAxes.profile profileValue;
  };

  # NixOS 与 nix-darwin 共享的 Home Manager 集成配置。
  #
  # 列出即启用：env/base/home 只含基线，其余由 hosts/<hostname>/envs.nix 与 units.nix
  # 决定，host metadata 只提供内容需要的平台与硬件事实。
  #
  # 一台机器的一切都在 hosts/<hostname>/ 之下：system.nix 是系统事实，
  # knobs.nix 是可选的 zine.* knob 覆盖（不存在即无覆盖）。是否存在
  # User Environment 由 inventory 的 userEnvironment 声明，不由文件是否在场推断。
  mkHomeManagerModule = hostname: host: let
    fullHost = mkHost hostname host;
    knobsFile = ../hosts/${hostname}/knobs.nix;
  in {
    home-manager.useGlobalPkgs = true;
    home-manager.useUserPackages = true;
    home-manager.backupFileExtension = "backup";
    home-manager.extraSpecialArgs = {
      inherit inputs vars extraLibs;
      # hostname 与系统侧一致：模块需要主机名时用它，不读 host.name（结构 lint 的 R1
      # 禁止任何按主机名分支的 host 引用）。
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
      # Machine File 是可选的：绝大多数主机没有 user 级差异，不该被迫留一个
      # 空模块。文件不在场等价于没有覆盖。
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
          # 主机名是 Host Inventory 的 attr key，不属于机器事实：在这里设一次，
          # hosts/<hostname>/system.nix 不再重复写 networking.hostName。
          {networking.hostName = hostname;}
          # env/base/nixos 只无条件导入基线；子系统由 envs.nix 决定。
          ../env/base/nixos
        ]
        # 主机事实（system.nix 必有，hardware.nix 按需）。
        ++ hostFiles hostname
        # 机器文件列出的子系统与 unit，各取它们的 NixOS 侧。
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
          # 同 mkSystem：主机名只有 inventory.nix 一处来源。
          {networking.hostName = hostname;}
          # env/base/darwin 只有基线；Darwin 目前没有子系统。
          ../env/base/darwin
        ]
        ++ hostFiles hostname
        ++ unitFiles hostname "darwin.nix";
    };
}
