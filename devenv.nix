{pkgs, ...}: {
  languages.nix.enable = true;

  # On Darwin the nixpkgs apple-sdk setup hook points DEVELOPER_DIR at the
  # Nix SDK, which breaks the /usr/bin/xcodebuild shim. enterShell runs after
  # the setup hooks, so point it back at the real Xcode to make Apple tools
  # work inside the dev shell.
  enterShell = pkgs.lib.optionalString pkgs.stdenv.isDarwin ''
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  '';

  git-hooks.hooks = {
    alejandra.enable = true;
    deadnix.enable = true;
    statix.enable = true;

    lint-skills = {
      enable = true;
      name = "lint-skills";
      entry = "python3 scripts/lint-skills.py --root modules/home/pi/extensions/pi-pstack/pstack/skills --flat";
      language = "system";
      files = "^modules/home/pi/extensions/pi-pstack/pstack/skills/";
      pass_filenames = false;
    };
  };

  packages = with pkgs; [
    cachix
    curl
    git
    alejandra
    deadnix
    statix
    sops
    ssh-to-age
    just
    python3
  ];
}
