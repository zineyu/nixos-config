{
  ...
}:

{
  config = {
    # nixos-rebuild / darwin-rebuild 的前端：闭包 diff + 自己提权（不要写 sudo nh）。
    # `nh home` 在这里用不上：本 flake 不暴露 homeConfigurations。
    programs.nh.enable = true;

    # 不设 flake / osFlake / homeFlake / darwinFlake：仓库路径各主机不同，
    # nh 按 cwd 推断，Justfile 显式传 `.#<host>`。

    # 不开 clean：NixOS 侧已有 nix.gc（modules/nixos/common/nix.nix），
    # 再挂一个定时器就是两套 GC。
  };
}
