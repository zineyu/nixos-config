{
  programs.nixvim.plugins.gitsigns = {
    enable = true;
    settings.current_line_blame = true;
  };

  programs.nixvim.keymaps = [
    {
      mode = "n";
      key = "]h";
      action.__raw = ''
        function()
          if vim.wo.diff then
            vim.cmd.normal({ "]c", bang = true })
          else
            require("gitsigns").nav_hunk("next")
          end
        end
      '';
      options.desc = "Next hunk";
    }
    {
      mode = "n";
      key = "[h";
      action.__raw = ''
        function()
          if vim.wo.diff then
            vim.cmd.normal({ "[c", bang = true })
          else
            require("gitsigns").nav_hunk("prev")
          end
        end
      '';
      options.desc = "Previous hunk";
    }
    {
      mode = "n";
      key = "<leader>hs";
      action.__raw = ''function() require("gitsigns").stage_hunk() end'';
      options.desc = "Stage hunk";
    }
    {
      mode = "v";
      key = "<leader>hs";
      action.__raw = ''function() require("gitsigns").stage_hunk({ vim.fn.line("."), vim.fn.line("v") }) end'';
      options.desc = "Stage hunk";
    }
    {
      mode = "n";
      key = "<leader>hr";
      action.__raw = ''function() require("gitsigns").reset_hunk() end'';
      options.desc = "Reset hunk";
    }
    {
      mode = "v";
      key = "<leader>hr";
      action.__raw = ''function() require("gitsigns").reset_hunk({ vim.fn.line("."), vim.fn.line("v") }) end'';
      options.desc = "Reset hunk";
    }
    {
      mode = "n";
      key = "<leader>hp";
      action.__raw = ''function() require("gitsigns").preview_hunk() end'';
      options.desc = "Preview hunk";
    }
    {
      mode = "n";
      key = "<leader>hb";
      action.__raw = ''function() require("gitsigns").blame_line({ full = true }) end'';
      options.desc = "Blame line";
    }
    {
      mode = "n";
      key = "<leader>hd";
      action.__raw = ''function() require("gitsigns").diffthis() end'';
      options.desc = "Diff this";
    }
  ];
}
