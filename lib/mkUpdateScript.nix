# 生成基于 nix-update 的 `passthru.updateScript`（flake 属性、单平台）。
#
# 配方自己的 `src` 拉取、version 与 hash 改写都由 nix-update 完成，本 helper 只
# 固化"必须从 flake 根目录运行"这一前提，并让四个简单配方共用同一个入口。
{
  writeShellApplication,
  nix-update,
  git,
}: {
  # updateScript 的名字，只影响 `nix run` 的报错信息。
  name,
  # flake 属性名（= 配方所在目录名），传给 `nix-update --flake`。
  attr,
}:
writeShellApplication {
  inherit name;
  runtimeInputs = [
    nix-update
    git
  ];
  # 需在 flake 根目录运行：nix-update 以 cwd 为 import path。
  text = ''
    exec nix-update --flake ${attr} "$@"
  '';
}
