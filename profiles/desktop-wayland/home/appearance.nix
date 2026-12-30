{inputs, ...}: {
  imports = [inputs.catppuccin.homeModules.catppuccin];

  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "macchiato";
    accent = "blue";

    cursors.enable = false;
    thunderbird.enable = false;
  };

  stylix.targets = {
    bat.enable = false;
    btop.enable = false;
    fcitx5.enable = false;
    fish.enable = false;
    fzf.enable = false;
    gtk.enable = false;
    hyprlock.enable = false;
    kitty.enable = false;
    lazygit.enable = false;
    mpv.enable = false;
    nixvim.enable = false;
    starship.enable = false;
    vscode.enable = false;
    yazi.enable = false;
    zathura.enable = false;
    zed.enable = false;
    zellij.enable = false;

    zen-browser.profileNames = ["f03mub95.Default (release)"];
  };
}
