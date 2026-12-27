{pkgs, ...}: {
  imports = [
    ../../profiles/base/darwin.nix
    ../../profiles/home/cli.nix
    ../../profiles/home/gui.nix
    ../../modules/system/easytier-darwin.nix
    ../../modules/system/mihomo-darwin.nix
    ../../modules/system/sshd-darwin.nix
  ];

  # 首次启用前需将管理员 age identity 复制到 /var/lib/sops-nix/key.txt（见 docs/secrets.md）。
  sops = {
    defaultSopsFile = ../../secrets/macbook-air-01.yaml;
    age = {
      keyFile = "/var/lib/sops-nix/key.txt";
      sshKeyPaths = [];
    };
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
