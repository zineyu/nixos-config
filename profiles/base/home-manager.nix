# NixOS 与 nix-darwin 共享的 Home Manager 底座接入。
# 这里不声明 home-manager.users，因此无用户环境的服务器（aliyun-01）不会生成用户闭包；
# 需要用户环境的主机导入 profiles/home/cli.nix 即可启用 zine 用户配置。
{
  extraLibs,
  inputs,
  vars,
  ...
}: {
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = {
      inherit inputs vars extraLibs;
    };
    sharedModules = [
      inputs.sops-nix.homeManagerModules.sops
    ];
  };
}
