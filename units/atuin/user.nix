{config, ...}: {
  config = {
    sops.secrets.atuin_key = {
      sopsFile = ../../secrets/atuin.yaml;
      mode = "0400";
    };

    programs.atuin = {
      enable = true;
      enableFishIntegration = true;
      settings = {
        sync_address = "https://atuin.zineyu.cn";
        filter_mode = "session";
        keymap_mode = "vim-insert";
      };
    };

    home.file.".local/share/atuin/key".source =
      config.lib.file.mkOutOfStoreSymlink config.sops.secrets.atuin_key.path;
  };
}
