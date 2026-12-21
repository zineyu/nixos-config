# NixOS-WSL 基线：继承 NixOS 基线并叠入 nixos-wsl 运行时。
{
  inputs,
  lib,
  ...
}: {
  imports = [
    ./nixos.nix
    inputs.nixos-wsl.nixosModules.default
  ];

  wsl = {
    enable = true;
    defaultUser = "zine";
  };

  # WSL 无需物理 TTY：禁用 getty@ 模板与 autovt@tty1。
  systemd.services."getty@".enable = lib.mkForce false;
  systemd.services."autovt@tty1".enable = lib.mkForce false;
}
