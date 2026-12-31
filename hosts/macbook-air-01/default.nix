{pkgs, ...}: {
  imports = [
    ../../profiles/base/darwin.nix
    ../../profiles/home/cli.nix
    ../../profiles/home/gui.nix
    ../../modules/system/easytier-darwin.nix
    ../../modules/system/mihomo-darwin.nix
    ../../modules/system/sshd-darwin.nix
  ];

  # 本机独立 age host key（不再复用管理员密钥），首次启用前在目标机生成 /var/lib/sops-nix/key.txt。
  sops.age = {
    keyFile = "/var/lib/sops-nix/key.txt";
    sshKeyPaths = [];
  };

  fonts.packages = [pkgs.maple-mono.NF-CN];

  nix-homebrew = {
    enable = true;
    user = "zine";
  };

  homebrew = {
    enable = true;
    user = "zine";
    brews = [
      # mas is required by homebrew.masApps to install Mac App Store apps.
      "mas"
    ];
    casks = [
      "orbstack"
      "jordanbaird-ice"
      "karabiner-elements"
    ];
    masApps = {
      Xcode = 497799835;
    };
    onActivation.cleanup = "none";
  };

  home-manager.users.zine.imports = [
    ../../modules/home/karabiner
    ../../modules/home/rime-darwin.nix
  ];

  system.stateVersion = 6;
}
