{
  programs.nixvim.plugins = {
    # 自动括号配对（补全确认的函数括号由 blink.cmp auto_brackets 处理）
    nvim-autopairs.enable = true;

    # mini.surround：gsaiw" 加包围、gsr"' 改包围、gsd" 删包围（使用 gs 前缀避免与 flash.nvim 的 s 冲突）
    # mini.icons：为 blink.cmp / which-key 提供更精致的图标
    # mini.files：米勒柱式文件管理器，目录即 buffer，编辑文本即文件操作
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
        # 关闭 buffer 但保留窗口布局（原生 :bd 会连窗口一起关）
        bufremove = {};
        # 增强文本对象：支持 next/last（如 cin) / danf），并接入 treesitter 文本对象：
        # af/if（函数）、ac/ic（类）、aa/ia（参数）、ao/io（条件/循环块）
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
        # Alt+h/j/k/l 移动当前行或选区
        move = {};
        files = {
          windows = {
            preview = true;
            width_preview = 60;
          };
          options = {
            # 作为默认文件浏览器（nvim <dir> 时自动接管，无需额外 autocmd）
            use_as_default_explorer = true;
            # 删除的文件移入 ~/.local/share/nvim/mini.files/trash 而非永久删除
            permanent_delete = false;
          };
        };
      };
      # 兼容只认 nvim-web-devicons 的插件
      mockDevIcons = true;
    };

    todo-comments = {
      enable = true;
      settings.signs = true;
    };

    illuminate.enable = true;

    guess-indent.enable = true;
  };

  programs.nixvim.keymaps = [
    {
      mode = "n";
      key = "<leader>ft";
      action = "<cmd>TodoTelescope<cr>";
      options.desc = "Find TODOs";
    }
    {
      mode = "n";
      key = "<leader>bd";
      action.__raw = "function() require('mini.bufremove').delete(0, false) end";
      options.desc = "Delete buffer (keep window)";
    }
    {
      # 打开状态则关闭，关闭状态则在当前文件位置打开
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
}
