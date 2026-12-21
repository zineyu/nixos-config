# macOS Rime 输入法（Squirrel + 雾凇拼音 + 小鹤双拼）。
{
  lib,
  pkgs,
  ...
}: let
  squirrel = pkgs.callPackage ../../pkgs/squirrel/package.nix {};
  squirrelApp = "${squirrel}/Library/Input Methods/Squirrel.app";
  rimeFlypy = pkgs.callPackage ../../pkgs/rime-flypy/package.nix {};
  rimeData = pkgs.symlinkJoin {
    name = "rime-data-combined";
    paths = [
      pkgs.rime-ice
      rimeFlypy
    ];
  };
in {
  home.packages = [
    pkgs.rime-ice
    rimeFlypy
    squirrel
  ];

  home.file = {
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

  home.activation.registerSquirrel = lib.hm.dag.entryAfter ["linkGeneration"] ''
    squirrel="$HOME/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel"
    if [[ -x "$squirrel" ]]; then
      run "$squirrel" --register-input-source
      run "$squirrel" --enable-input-source
      run "$squirrel" --reload
    fi
  '';
}
