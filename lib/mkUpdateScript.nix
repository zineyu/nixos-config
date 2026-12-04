# 生成基于 nix-update 的 `passthru.updateScript`（flake 属性、单平台）。
#
# 配方自己的 `src` 拉取、version 与 hash 改写都由 nix-update 完成，本 helper 只
# 固化「必须从 flake 根目录运行」这一前提，并让简单配方共用同一个入口。
{
  writeShellApplication,
  nix-update,
  git,
  lib,
}: {
  # updateScript 的名字，只影响 `nix run` 的报错信息。
  name,
  # flake 属性名（= 配方所在目录名），传给 `nix-update --flake`。
  attr,
  # 配方用 fetchCargoVendor（声明 `cargoHash`）时打开：nix-update 用
  # `cargoDeps.vendorStaging` 的 prefetch 求新 hash，偶发只写回 version 与 src.hash、
  # 不写回 cargoHash。更新后按配方声明的 hash 重建 vendor 目录，这种状态就会以
  # hash mismatch 让 updateScript 失败，而不是写出不可构建的配方。
  verifyCargoVendor ? false,
  # 上游不提交 Cargo.lock（lock 由配方自带）时打开：nix-update 只写 version 与
  # src.hash，不重新解析依赖，依赖集合一变 vendor 目录就对不上 lock。打开后版本
  # 变化时由 nix-update 用新源码 `cargo generate-lockfile` 并把 lock 写回配方目录。
  generateLockfile ? false,
  # 透传给 nix-update 的额外参数，典型用途是版本号形态：无 tag 的包需要
  # `--version=unstable`（版本号由提交日期推导）。
  extraArgs ? [],
}:
writeShellApplication {
  inherit name;
  runtimeInputs = [
    nix-update
    git
  ];
  # 需在 flake 根目录运行：nix-update 以 cwd 为 import path。
  text = let
    updateArgs = ["--flake"] ++ extraArgs ++ lib.optional generateLockfile "--generate-lockfile";
  in
    ''
      nix-update ${lib.escapeShellArgs updateArgs} ${attr} "$@"
    ''
    + lib.optionalString verifyCargoVendor ''
      # cargoHash 校验：hash 未随上游 Cargo.lock 更新时在此失败。
      nix build ".#${attr}.cargoDeps.vendorStaging" --no-link
    '';
}
