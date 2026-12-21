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
    home.packages = lib.optionals isDarwin [
      pkgs.rime-ice
      rimeFlypy
      squirrel
    ];

    home.file = lib.mkIf isDarwin {
      "Library/Input Methods/Squirrel.app".source = squirrelApp;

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
