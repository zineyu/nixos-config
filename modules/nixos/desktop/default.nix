{
  host,
  inputs,
  lib,
  ...
}: {
  # lint-allow-imports-gate: 第三方模块（aagl）的断言与 option 无法在模块体内
  # 关闭，只能在入口整棵按 gate 导入。
  imports = lib.optionals (host.hasTag "gui") [
    inputs.aagl.nixosModules.default

    ./audio.nix
    ./bluetooth.nix
    ./desktop.nix
    ./input-method.nix
    ./kanata.nix
    ./networking.nix
    ./nixpak.nix
    ./packages.nix
    ./steam.nix
  ];
}
