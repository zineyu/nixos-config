{
  programs.nixvim.plugins.bufferline = {
    enable = true;
    settings.options = {
      diagnostics = "nvim_lsp";
    };
  };

  programs.nixvim.keymaps = [
    {
      mode = "n";
      key = "<S-h>";
      action = "<cmd>BufferLineCyclePrev<cr>";
      options.desc = "Previous buffer";
    }
    {
      mode = "n";
      key = "<S-l>";
      action = "<cmd>BufferLineCycleNext<cr>";
      options.desc = "Next buffer";
    }
    {
      mode = "n";
      key = "<leader>bp";
      action = "<cmd>BufferLineTogglePin<cr>";
      options.desc = "Toggle pin buffer";
    }
    {
      mode = "n";
      key = "<leader>bo";
      action = "<cmd>BufferLineCloseOthers<cr>";
      options.desc = "Close other buffers";
    }
    {
      mode = "n";
      key = "<leader>bl";
      action = "<cmd>BufferLineCloseRight<cr>";
      options.desc = "Close buffers to the right";
    }
    {
      mode = "n";
      key = "<leader>bh";
      action = "<cmd>BufferLineCloseLeft<cr>";
      options.desc = "Close buffers to the left";
    }
  ];
}
