{pkgs, ...}: {
  programs.nixvim.plugins.conform-nvim = {
    enable = true;
    settings = {
      format_on_save = {
        timeout_ms = 1000;
        lsp_format = "fallback";
      };
      formatters_by_ft = {
        nix = ["alejandra"];
        lua = ["stylua"];
        "_" = ["trim_whitespace"];
      };
      formatters = {
        alejandra.command = "${pkgs.alejandra}/bin/alejandra";
        stylua.command = "${pkgs.stylua}/bin/stylua";
      };
    };
  };
}
