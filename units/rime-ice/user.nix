{
  lib,
  pkgs,
  ...
}: let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  squirrel = pkgs.callPackage ../squirrel/package.nix {};
  squirrelApp = "${squirrel}/Library/Input Methods/Squirrel.app";
  rimeFlypy = pkgs.callPackage ../rime-flypy/package.nix {};
  rimeData = pkgs.symlinkJoin {
    name = "rime-data-combined";
    paths = [
      pkgs.rime-ice
      rimeFlypy
    ];
  };
in {
  config = {
    # rime-ice 与 rime-flypy 的用户侧消费方在 macOS（Squirrel 的 Rime 数据目录）。
    # Linux 上由 env/desktop/system/input-method.nix 放进 fcitx5 addons。
    home.packages = lib.optionals isDarwin [
      pkgs.rime-ice
      rimeFlypy
      squirrel
    ];

    home.file = lib.mkIf isDarwin {
      "Library/Input Methods/Squirrel.app".source = squirrelApp;

      # Keep Rime's generated build products and user dictionaries writable
      # while linking the packaged schema files individually from the store.
      "Library/Rime" = {
        source = "${rimeData}/share/rime-data";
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
