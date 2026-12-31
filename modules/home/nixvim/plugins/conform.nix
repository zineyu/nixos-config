{pkgs, ...}: {
  programs.nixvim = {
    plugins.conform-nvim = {
      enable = true;
      settings = {
        format_on_save = ''
          function(bufnr)
            if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
              return
            end
            return {
              timeout_ms = 1000,
              lsp_format = "fallback",
            }
          end
        '';
        formatters_by_ft = {
          nix = ["alejandra"];
          lua = ["stylua"];
          python = [
            "ruff_organize_imports"
            "ruff_format"
          ];
        };
        formatters = {
          alejandra.command = "${pkgs.alejandra}/bin/alejandra";
          stylua.command = "${pkgs.stylua}/bin/stylua";
        };
      };
    };

    keymaps = [
      {
        mode = [
          "n"
          "v"
        ];
        key = "<leader>cf";
        action.__raw = ''function() require("conform").format({ async = true, lsp_format = "fallback" }) end'';
        options.desc = "Format buffer";
      }
    ];
  };
}
