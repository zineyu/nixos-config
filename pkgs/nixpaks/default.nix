# NixPak 沙盒包装的桌面应用（QQ / WeChat）。
# 不再作为全局 nixpkgs overlay 注入，由需要它们的模块直接按路径调用。
{
  inputs,
  pkgs,
}: let
  mkNixPak = inputs.nixpak.lib.nixpak {
    inherit pkgs;
    inherit (pkgs) lib;
  };
in {
  qq = pkgs.callPackage ./qq.nix {inherit mkNixPak;};
  wechat = pkgs.callPackage ./wechat.nix {inherit mkNixPak;};
}
