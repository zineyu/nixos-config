{
  pkgs,
  inputs,
  ...
}: {
  languages.nix.enable = true;

  # On Darwin the nixpkgs apple-sdk setup hook points DEVELOPER_DIR at the
  # Nix SDK, which breaks the /usr/bin/xcodebuild shim. enterShell runs after
  # the setup hooks, so point it back at the real Xcode to make Apple tools
  # work inside the dev shell.
  enterShell = pkgs.lib.optionalString pkgs.stdenv.isDarwin ''
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  '';

  # scripts/lint-structure.py 用 tree-sitter 读 Nix 语法树；语法库由 nixpkgs 的
  # grammar 与 CLI 一起构建，ABI 与 python 绑定对齐。
  env.NIX_TREE_SITTER_NIX = "${pkgs.tree-sitter.withPlugins (ps: [ps.tree-sitter-nix])}/nix.so";

  git-hooks.hooks = {
    alejandra.enable = true;
    deadnix.enable = true;
    statix.enable = true;

    # 结构 lint 与技能树规范此前只在 `nix flake check` 里跑，
    # 本地提交不拦，于是“本地绿、CI 红”。两个脚本都只读文件、秒级完成。
    lint-structure = {
      enable = true;
      name = "lint-structure";
      entry = "python3 scripts/lint-structure.py";
      language = "system";
      files = "\\.(nix|py)$";
      pass_filenames = false;
    };

    lint-skills = {
      enable = true;
      name = "lint-skills";
      entry = "python3 scripts/lint-skills.py --root programs/dev/pi/extensions/pi-pstack/pstack/skills --flat";
      language = "system";
      files = "^programs/dev/pi/extensions/pi-pstack/pstack/skills/";
      pass_filenames = false;
    };

    # 规则自测：每条规则一正一反，防止规则悄悄退化。
    lint-structure-tests = {
      enable = true;
      name = "lint-structure-tests";
      entry = "python3 scripts/test-lint-structure.py";
      language = "system";
      files = "\\.(nix|py)$";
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
    (python3.withPackages (ps: [ps.tree-sitter]))
    inputs.deploy-rs.packages.${stdenv.hostPlatform.system}.deploy-rs
  ];
}
