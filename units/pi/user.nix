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

  builtExtensionDirs = {
    pi-fff = pkgs.callPackage ../pi-fff/package.nix {};
  };
  builtExtensionLinks =
    pkgs.lib.mapAttrs' (
      name: dir:
        pkgs.lib.nameValuePair ".pi/agent/extensions/${name}" {
          source = dir;
        }
    )
    builtExtensionDirs;

  agentLinks = linkDir ".pi/agent/agents" ./extensions/pi-pstack/pstack/agents;

  piPackage = inputs.pi.packages.${pkgs.stdenv.hostPlatform.system}.pi;
in {
  config = {
    home.file =
      linkDir ".pi/agent/extensions" extensionsDir
      // builtExtensionLinks
      // agentLinks;
    home.packages = [piPackage];
  };
}
