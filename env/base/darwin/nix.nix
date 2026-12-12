let
  shared = import ../../../lib/nix-settings.nix;
in {
  # Darwin 侧的 nix 守护进程设置，与 env/base/nixos/nix.nix 对称。
  nix.settings =
    shared
    // {
      trusted-users = ["zine"];
    };

  # nix-darwin 用 launchd 的 StartCalendarInterval 而不是 NixOS 的 `dates`，
  # 默认每周日 03:15。
  nix.gc = {
    automatic = true;
    options = "--delete-older-than 30d";
  };

  nixpkgs.config.allowUnfree = true;
}
