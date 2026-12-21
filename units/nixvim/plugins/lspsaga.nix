{
  programs.nixvim.plugins.lspsaga = {
    enable = true;
    settings = {
      ui.border = "rounded";
      lightbulb.enable = false;
      scroll_preview = {
        scroll_down = "<C-d>";
        scroll_up = "<C-u>";
      };
      symbol_in_winbar.enable = true;
    };
  };

  programs.nixvim.keymaps = [
    {
      mode = "n";
      key = "K";
      action = "<cmd>Lspsaga hover_doc ++keep<cr>";
      options.desc = "Hover doc";
    }
    {
      mode = "n";
      key = "gl";
      action.__raw = ''
        function()
          vim.diagnostic.open_float({
            border = "rounded",
            format = function(d)
              if not vim.bo[vim.api.nvim_get_current_buf()].filetype == "rust" then
                return d.message
              end
              return d.message:find("\\n`$") and d.message:gsub("\\n`$", "`") or d.message
            end,
            header = "",
            prefix = { "• ", "Title" },
            focus = false,
          })
        end
      '';
      options.desc = "Line diagnostics";
    }
    {
      mode = "n";
      key = "gd";
      action = "<cmd>Lspsaga goto_definition<cr>";
      options.desc = "Goto definition";
    }
    {
      mode = "n";
      key = "gr";
      action = "<cmd>Lspsaga finder<cr>";
      options.desc = "Find references";
    }
    {
      mode = [
        "n"
        "v"
      ];
      key = "<leader>ca";
      action = "<cmd>Lspsaga code_action<cr>";
      options.desc = "Code action";
    }
    {
      mode = "n";
      key = "<leader>rn";
      action = "<cmd>Lspsaga rename<cr>";
      options.desc = "Rename";
    }
    {
      mode = "n";
      key = "[d";
      action = "<cmd>Lspsaga diagnostic_jump_prev<cr>";
      options.desc = "Previous diagnostic";
    }
    {
      mode = "n";
      key = "]d";
      action = "<cmd>Lspsaga diagnostic_jump_next<cr>";
      options.desc = "Next diagnostic";
    }
  ];
}
