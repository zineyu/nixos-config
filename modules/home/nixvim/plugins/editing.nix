{
  programs.nixvim.plugins = {
    nvim-autopairs.enable = true;

    mini = {
      enable = true;
      modules = {
        surround = {
          mappings = {
            add = "gsa";
            delete = "gsd";
            find = "gsf";
            find_left = "gsF";
            highlight = "gsh";
            replace = "gsr";
          };
        };
        icons = {};
        bufremove = {};
        ai = {
          n_lines = 500;
          custom_textobjects = {
            f.__raw = ''require("mini.ai").gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" })'';
            c.__raw = ''require("mini.ai").gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" })'';
            a.__raw = ''require("mini.ai").gen_spec.treesitter({ a = "@parameter.outer", i = "@parameter.inner" })'';
            o.__raw = ''
              require("mini.ai").gen_spec.treesitter({
                a = { "@conditional.outer", "@loop.outer" },
                i = { "@conditional.inner", "@loop.inner" },
              })
            '';
          };
        };
        move = {};
        files = {
          windows = {
            preview = true;
            width_preview = 60;
          };
          options = {
            use_as_default_explorer = true;
            permanent_delete = false;
          };
        };
      };
      mockDevIcons = true;
    };

    todo-comments = {
      enable = true;
      settings.signs = true;
    };

    guess-indent.enable = true;
  };

  programs.nixvim.keymaps = [
    {
      mode = "n";
      key = "<leader>ft";
      action.__raw = "function() Snacks.picker.todo_comments() end";
      options.desc = "Find TODOs";
    }
    {
      mode = "n";
      key = "<leader>bd";
      action.__raw = "function() require('mini.bufremove').delete(0, false) end";
      options.desc = "Delete buffer (keep window)";
    }
    {
      mode = "n";
      key = "<leader>e";
      action.__raw = ''
        function()
          if not require("mini.files").close() then
            require("mini.files").open(vim.api.nvim_buf_get_name(0))
          end
        end
      '';
      options.desc = "Toggle file explorer";
    }
    {
      mode = "n";
      key = "<leader>o";
      action.__raw = "function() require('mini.files').open(vim.uv.cwd()) end";
      options.desc = "Open explorer at cwd";
    }
  ];

  programs.nixvim.autoCmd = [
    {
      event = "User";
      pattern = "MiniFilesActionRename";
      callback.__raw = ''
        function(event)
          Snacks.rename.on_rename_file(event.data.from, event.data.to)
        end
      '';
    }
  ];
}
