{
  substituters = [
    "https://zineyu.cachix.org"
    "https://ezkea.cachix.org"
    "https://cache.numtide.com"
    "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
    "https://cache.nixos.org"
  ];
  trusted-public-keys = [
    "zineyu.cachix.org-1:4kqwIJ5aUfEIKoqyUi2K5C0faktcdHt3BTMs/P3QYnI="
    "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
    "ezkea.cachix.org-1:ioBmUbJTZIKsHmWWXPe1FSFbeVe+afhfgqgTSNd34eI="
    "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
  ];
  experimental-features = [
    "nix-command"
    "flakes"
  ];
}
