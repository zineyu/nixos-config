pkgs: {
  attr,
  # 包使用 fetchCargoVendor（声明 `cargoHash`）时打开：nix-update 用
  # `cargoDeps.vendorStaging` 的 prefetch 求新 hash，偶发只写回 version 与 src.hash、
  # 不写回 cargoHash。更新后按 package.nix 声明的 hash 重建 vendor 目录，这种状态就会以
  # hash mismatch 让 updateScript 失败，而不是写出不可构建的包定义。
  verifyCargoVendor ? false,
  generateLockfile ? false,
  extraArgs ? [],
}:
pkgs.writeShellApplication {
  name = "update-${attr}";
  runtimeInputs = [
    pkgs.nix-update
    pkgs.git
  ];
  text = let
    inherit (pkgs) lib;
    updateArgs = ["--flake"] ++ extraArgs ++ lib.optional generateLockfile "--generate-lockfile";
  in
    ''
      nix-update ${lib.escapeShellArgs updateArgs} ${lib.escapeShellArg attr} "$@"
    ''
    + lib.optionalString verifyCargoVendor ''
      nix build ".#${attr}.cargoDeps.vendorStaging" --no-link
    '';
}
