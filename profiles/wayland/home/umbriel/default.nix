{pkgs, ...}: let
  config =
    pkgs.runCommand "umbriel-config.toml" {
      nativeBuildInputs = [pkgs.umbriel];
    } ''
      umbriel config validate -c ${./config.toml}
      cp ${./config.toml} $out
    '';
in {
  xdg.configFile."umbriel/config.toml".source = config;
}
