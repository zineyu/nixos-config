# 生成基于 nix-update 的 `passthru.updateScript`。必须在 flake 根目录运行。
#
# 依赖从 pkgs 取：package.nix 只写
#   passthru.updateScript = import ../../lib/mkUpdateScript.nix pkgs {attr = "jj-bond";};
# 不再重复 `inherit writeShellApplication nix-update git lib`，脚本名由 attr 推导成
# `update-<attr>`。这个文件加参数时只改这里，不改每个包定义。
pkgs: {
  # flake 属性名（= 包所在目录名），传给 `nix-update --flake`。
  attr,
  # 包使用 fetchCargoVendor（声明 `cargoHash`）时打开：nix-update 用
  # `cargoDeps.vendorStaging` 的 prefetch 求新 hash，偶发只写回 version 与 src.hash、
  # 不写回 cargoHash。更新后按 package.nix 声明的 hash 重建 vendor 目录，这种状态就会以
  # hash mismatch 让 updateScript 失败，而不是写出不可构建的包定义。
  verifyCargoVendor ? false,
  # 上游不提交 Cargo.lock（lock 随 package.nix 维护）时打开：nix-update 只写 version 与
  # src.hash，不重新解析依赖，依赖集合一变 vendor 目录就对不上 lock。打开后版本
  # 变化时由 nix-update 用新源码 `cargo generate-lockfile` 并把 lock 写回包目录。
  generateLockfile ? false,
  # 透传给 nix-update 的额外参数，典型用途是版本号形态：无 tag 的包需要
  # `--version=unstable`（版本号由提交日期推导）。
  extraArgs ? [],
}:
pkgs.writeShellApplication {
  name = "update-${attr}";
  runtimeInputs = [
    pkgs.nix-update
    pkgs.git
  ];
  # 需在 flake 根目录运行：nix-update 以 cwd 为 import path。
  text = let
    inherit (pkgs) lib;
    updateArgs = ["--flake"] ++ extraArgs ++ lib.optional generateLockfile "--generate-lockfile";
  in
    ''
      nix-update ${lib.escapeShellArgs updateArgs} ${lib.escapeShellArg attr} "$@"
    ''
    + lib.optionalString verifyCargoVendor ''
      # cargoHash 校验：hash 未随上游 Cargo.lock 更新时在此失败。
      nix build ".#${attr}.cargoDeps.vendorStaging" --no-link
    '';
}
