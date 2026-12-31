{
  programs.nixvim = {
    plugins.snacks.settings.picker = {
      enabled = true;
      ui_select = true;
      matcher = {
        frecency = true;
        cwd_bonus = true;
      };
      formatters.file.filename_first = true;
      sources = {
        files.hidden = true;
        grep.hidden = true;
        # todo-comments.setup() 在 nixvim 生成的 init.lua 中早于 snacks.setup()，
        # 自动注册会被跳过，因此这里显式注册 todo_comments source。
        todo_comments.__raw = ''require("todo-comments.snacks").source'';
        noice.__raw = ''require("noice.integrations.snacks").source'';
      };
      actions = {
        trouble_open.__raw = ''require("trouble.sources.snacks").actions.trouble_open'';
        flash.__raw = ''
          function(picker)
            require("flash").jump({
              pattern = "^",
              label = { after = { 0, 0 } },
              search = {
                mode = "search",
                exclude = {
                  function(win)
                    return vim.bo[vim.api.nvim_win_get_buf(win)].filetype ~= "snacks_picker_list"
                  end,
                },
              },
              action = function(match)
                local idx = picker.list:row2idx(match.pos[1])
                picker.list:_move(idx, true, true)
              end,
            })
          end
        '';
      };
      win = {
        input.keys = {
          "<a-s>" = {
            __unkeyed-1 = "flash";
            mode = [
              "n"
              "i"
            ];
          };
          "<c-t>" = {
            __unkeyed-1 = "trouble_open";
            mode = [
              "n"
              "i"
            ];
          };
        };
        list.keys = {
          "s" = "flash";
          "<c-t>" = "trouble_open";
        };
      };
    };

    keymaps = [
      {
        mode = "n";
        key = "<leader><space>";
        action.__raw = "function() Snacks.picker.smart() end";
        options.desc = "Smart find files";
      }
      {
        mode = "n";
        key = "<leader>ff";
        action.__raw = "function() Snacks.picker.files() end";
        options.desc = "Find files";
      }
      {
        mode = "n";
        key = "<leader>fg";
        action.__raw = "function() Snacks.picker.grep() end";
        options.desc = "Live grep";
      }
      {
        mode = [
          "n"
          "x"
        ];
        key = "<leader>fw";
        action.__raw = "function() Snacks.picker.grep_word() end";
        options.desc = "Grep word / selection";
      }
      {
        mode = "n";
        key = "<leader>fb";
        action.__raw = "function() Snacks.picker.buffers() end";
        options.desc = "Buffers";
      }
      {
        mode = "n";
        key = "<leader>fr";
        action.__raw = "function() Snacks.picker.recent() end";
        options.desc = "Recent files";
      }
      {
        mode = "n";
        key = "<leader>fR";
        action.__raw = "function() Snacks.picker.resume() end";
        options.desc = "Resume last picker";
      }
      {
        mode = "n";
        key = "<leader>fp";
        action.__raw = "function() Snacks.picker.projects() end";
        options.desc = "Projects";
      }
      {
        mode = "n";
        key = "<leader>fl";
        action.__raw = "function() Snacks.picker.lines() end";
        options.desc = "Buffer lines";
      }
      {
        mode = "n";
        key = "<leader>fh";
        action.__raw = "function() Snacks.picker.help() end";
        options.desc = "Help tags";
      }
      {
        mode = "n";
        key = "<leader>fd";
        action.__raw = "function() Snacks.picker.diagnostics() end";
        options.desc = "Diagnostics";
      }
      {
        mode = "n";
        key = "<leader>fs";
        action.__raw = "function() Snacks.picker.lsp_symbols() end";
        options.desc = "LSP symbols";
      }
      {
        mode = "n";
        key = "<leader>fS";
        action.__raw = "function() Snacks.picker.lsp_workspace_symbols() end";
        options.desc = "LSP workspace symbols";
      }
      {
        mode = "n";
        key = "<leader>fk";
        action.__raw = "function() Snacks.picker.keymaps() end";
        options.desc = "Keymaps";
      }
      {
        mode = "n";
        key = "<leader>fc";
        action.__raw = "function() Snacks.picker.commands() end";
        options.desc = "Commands";
      }
      {
        mode = "n";
        key = "<leader>fu";
        action.__raw = "function() Snacks.picker.undo() end";
        options.desc = "Undo history";
      }
      {
        mode = "n";
        key = "<leader>fn";
        action.__raw = "function() Snacks.picker.notifications() end";
        options.desc = "Notifications";
      }
    ];
  };
}
