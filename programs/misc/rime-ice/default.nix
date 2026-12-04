{
  host,
  lib,
  pkgs,
  ...
}: let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  squirrel = pkgs.callPackage ../../../pkgs/squirrel/package.nix {};
  squirrelApp = "${squirrel}/Library/Input Methods/Squirrel.app";
in {
  config = lib.mkIf (host.hasTag "gui") {
    # rime-ice 的消费方在 macOS 侧（Squirrel 的 Rime 数据目录）。Linux 上由
    # modules/nixos/desktop/input-method.nix 把它放进 fcitx5 addons，重复安装
    # 只会让闭包里多一份没人读的数据。
    home.packages = lib.optionals isDarwin [
      pkgs.rime-ice
      squirrel
    ];

    home.file = lib.mkIf isDarwin {
      "Library/Input Methods/Squirrel.app".source = squirrelApp;

      # Keep Rime's generated build products and user dictionaries writable
      # while linking the packaged schema files individually from the store.
      "Library/Rime" = {
        source = "${pkgs.rime-ice}/share/rime-data";
        recursive = true;
      };

      "Library/Rime/default.custom.yaml".text = ''
        patch:
          __include: rime_ice_suggestion:/
      '';
    };

    home.activation.registerSquirrel = lib.mkIf isDarwin (
      lib.hm.dag.entryAfter ["linkGeneration"] ''
        squirrel="$HOME/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel"
        if [[ -x "$squirrel" ]]; then
          run "$squirrel" --register-input-source
          run "$squirrel" --enable-input-source
          run "$squirrel" --reload
        fi
      ''
    );
  };
}
