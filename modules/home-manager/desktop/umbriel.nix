# Umbriel：合成器本身的用户级配置。
#
# 合成器进程由会话启动（start-umbriel → umbriel.service），这里只声明它的
# config.toml。构建期跑一次 `umbriel config validate`，写错的配置不会进代。
{pkgs, ...}: let
  config =
    pkgs.runCommand "umbriel-config.toml" {
      nativeBuildInputs = [pkgs.umbriel];
    } ''
      umbriel config validate -c ${./umbriel/config.toml}
      cp ${./umbriel/config.toml} $out
    '';
in {
  xdg.configFile."umbriel/config.toml".source = config;
}
