# nix-index-database：预构建的 nix-index 数据库（每周更新），替代每台机器自己
# `nix-index` 一遍。上游模块把 `programs.nix-index.package` 换成带库的 wrapper，
# 并关掉 `programs.command-not-found`（两者互斥，见 nixpkgs 的同名模块）。
# `comma.enable` 再装一个同样带库的 `,`：`, firefox` 直接跑包里没装的程序。
{inputs, ...}: {
  imports = [inputs.nix-index-database.nixosModules.default];

  programs.nix-index-database.comma.enable = true;
}
