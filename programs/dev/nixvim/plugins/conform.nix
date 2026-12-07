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
      # formatter 二进制固定到 nix store，不依赖 devenv 提供
      formatters = {
        alejandra.command = "${pkgs.alejandra}/bin/alejandra";
        stylua.command = "${pkgs.stylua}/bin/stylua";
      };
    };
  };
}
