{
  programs.nixvim.plugins = {
    noice = {
      enable = true;
      settings = {
        lsp = {
          # signature help 交由 blink.cmp 负责，避免双重弹窗冲突
          signature.enabled = false;
          override = {
            "vim.lsp.util.convert_input_to_markdown_lines" = true;
            "vim.lsp.util.stylize_markdown" = true;
          };
        };
        presets = {
          bottom_search = true;
          command_palette = true;
          long_message_to_split = true;
          lsp_doc_border = true;
        };
      };
    };
    notify.enable = true;
  };
}
