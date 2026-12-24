{
  inputs,
  pkgs,
  ...
}: let
  extensionsDir = ./extensions;

  linkDir = targetPrefix: dir:
    builtins.listToAttrs (
      map (name: {
        name = "${targetPrefix}/${name}";
        value.source = dir + "/${name}";
      }) (builtins.attrNames (builtins.readDir dir))
    );

  # 带 npm 运行时依赖的扩展要构建出 node_modules 再链接，覆盖同名源码目录的链接。
  builtExtensionDirs = {
    pi-fff = pkgs.callPackage ../../../pkgs/pi-fff/package.nix {};
    penro-loop = pkgs.callPackage ../../../pkgs/penro-loop/package.nix {};
  };
  builtExtensionLinks =
    pkgs.lib.mapAttrs' (
      name: dir:
        pkgs.lib.nameValuePair ".pi/agent/extensions/${name}" {
          source = dir;
        }
    )
    builtExtensionDirs;

  # 随扩展发布的 subagent 定义：subagents 扩展只从 ~/.pi/agent/agents/ 读全局 agent。
  agentLinks = linkDir ".pi/agent/agents" ./extensions/pi-pstack/pstack/agents;

  piPackage = inputs.pi.packages.${pkgs.stdenv.hostPlatform.system}.pi;
in {
  home.file =
    linkDir ".pi/agent/extensions" extensionsDir
    // builtExtensionLinks
    // agentLinks;
  home.packages = [piPackage];
}
