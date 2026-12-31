{
  programs.nixvim = {
    opts = {
      cursorline = true;
      winborder = "rounded";
      foldcolumn = "1";
      foldlevel = 99;
      foldlevelstart = 99;
      foldenable = true;
      # 隐藏空行 ~ 符号，美化折叠标记
      fillchars = {
        eob = " ";
        fold = " ";
        foldopen = "▼";
        foldsep = " ";
        foldclose = "⏵";
      };
    };

    plugins = {
      dropbar.enable = true;

      rainbow-delimiters.enable = true;

      nvim-ufo = {
        enable = true;
        settings.provider_selector.__raw = ''
          function(bufnr, filetype, buftype)
            return { "treesitter", "indent" }
          end
        '';
      };

      snacks = {
        enable = true;
        settings = {
          bigfile.enabled = true;
          quickfile.enabled = true;
          input.enabled = true;
          notifier = {
            enabled = true;
            timeout = 3000;
          };
          indent = {
            enabled = true;
            indent.char = "▏";
            scope.enabled = true;
            animate.enabled = false;
          };
          words = {
            enabled = true;
            debounce = 200;
          };
          dashboard = {
            enabled = true;
            width = 48;
            pane_gap = 6;
            formats = {
              key.__raw = ''
                function(item)
                  return {
                    { "[", hl = "DashboardBracket" },
                    { item.key, hl = "key" },
                    { "]", hl = "DashboardBracket" },
                  }
                end
              '';
            };
            preset = {
              keys = [
                {
                  icon = " ";
                  key = "e";
                  desc = "New File";
                  action = ":ene | startinsert";
                }
                {
                  icon = "󰈞 ";
                  key = "f";
                  desc = "Find File";
                  action = ":lua Snacks.picker.files()";
                }
                {
                  icon = "󰈬 ";
                  key = "g";
                  desc = "Live Grep";
                  action = ":lua Snacks.picker.grep()";
                }
                {
                  icon = "󰉋 ";
                  key = "o";
                  desc = "File Explorer";
                  action = ":lua require('mini.files').open(vim.uv.cwd())";
                }
                {
                  icon = "󰓩 ";
                  key = "b";
                  desc = "Buffers";
                  action = ":lua Snacks.picker.buffers()";
                }
                {
                  icon = "󰄬 ";
                  key = "t";
                  desc = "Find TODOs";
                  action = ":lua Snacks.picker.todo_comments()";
                }
                {
                  icon = "󰋖 ";
                  key = "?";
                  desc = "Help Tags";
                  action = ":lua Snacks.picker.help()";
                }
                {
                  icon = "󰗼 ";
                  key = "q";
                  desc = "Quit";
                  action = ":qa";
                }
              ];
            };
            sections = [
              {
                __raw = ''
                  function(self)
                    local logo_lines = {
                      { "███╗   ██╗██╗██╗  ██╗██╗   ██╗██╗███╗   ███╗", hl = "DashboardLogo1" },
                      { "████╗  ██║██║╚██╗██╔╝██║   ██║██║████╗ ████║", hl = "DashboardLogo2" },
                      { "██╔██╗ ██║██║ ╚███╔╝ ██║   ██║██║██╔████╔██║", hl = "DashboardLogo3" },
                      { "██║╚██╗██║██║ ██╔██╗ ╚██╗ ██╔╝██║██║╚██╔╝██║", hl = "DashboardLogo4" },
                      { "██║ ╚████║██║██╔╝ ██╗ ╚████╔╝ ██║██║ ╚═╝ ██║", hl = "DashboardLogo5" },
                      { "╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝  ╚═══╝  ╚═╝╚═╝     ╚═╝", hl = "DashboardLogo6" },
                    }

                    local cwd = vim.uv.cwd() or ""
                    local short_cwd = vim.fn.fnamemodify(cwd, ":~")
                    if #short_cwd > 32 then
                      short_cwd = vim.fn.pathshorten(short_cwd)
                    end

                    local branch = nil
                    local dir = cwd
                    while dir and dir ~= "" do
                      if vim.fn.isdirectory(dir .. "/.jj") == 1 then
                        local out = vim.fn.system({
                          "jj",
                          "log",
                          "--ignore-working-copy",
                          "--no-graph",
                          "-r",
                          "@",
                          "-T",
                          "coalesce(bookmarks, change_id.shortest(8))",
                        })
                        if vim.v.shell_error == 0 then
                          out = vim.trim(out)
                          branch = out ~= "" and out or "jj"
                        else
                          branch = "jj"
                        end
                        break
                      end
                      local f = io.open(dir .. "/.git/HEAD", "r")
                      if f then
                        local head = f:read("*l")
                        f:close()
                        if head then
                          branch = head:match("^ref: refs/heads/(.+)$") or head:sub(1, 7)
                        end
                        break
                      end
                      local parent = vim.fn.fnamemodify(dir, ":h")
                      if parent == dir then
                        break
                      end
                      dir = parent
                    end

                    local v = vim.version()
                    local ver = string.format("v%d.%d.%d", v.major, v.minor, v.patch)
                    local two_pane = self._size.width >= (self.opts.width * 2 + self.opts.pane_gap)

                    local left = {}
                    if two_pane then
                      for _ = 1, 4 do
                        table.insert(left, {
                          pane = 1,
                          align = "center",
                          text = { { " " } },
                        })
                      end
                    end

                    for i, line in ipairs(logo_lines) do
                      table.insert(left, {
                        pane = 1,
                        align = "center",
                        padding = i == #logo_lines and 1 or 0,
                        text = { { line[1], hl = line.hl } },
                      })
                    end

                    table.insert(left, {
                      pane = 1,
                      align = "center",
                      padding = 1,
                      text = {
                        { "  ", hl = "DashboardNixIcon" },
                        { "NixOS", hl = "DashboardTagline" },
                        { "  ·  ", hl = "DashboardDot" },
                        { "  ", hl = "DashboardVimIcon" },
                        { "Neovim " .. ver, hl = "DashboardTagline" },
                      },
                    })

                    table.insert(left, {
                      pane = 1,
                      align = "center",
                      padding = 1,
                      text = { { string.rep("─", 40), hl = "DashboardDivider" } },
                    })

                    local meta_text = {
                      { "󰉋  ", hl = "DashboardCwdIcon" },
                      { short_cwd, hl = "DashboardCwdText" },
                    }
                    if branch then
                      table.insert(meta_text, { "   ", hl = "DashboardDot" })
                      table.insert(meta_text, { "  ", hl = "DashboardGitIcon" })
                      table.insert(meta_text, { branch, hl = "DashboardGitBranch" })
                    end
                    table.insert(left, {
                      pane = 1,
                      align = "center",
                      padding = 1,
                      text = meta_text,
                    })

                    table.insert(left, {
                      pane = 1,
                      align = "center",
                      padding = two_pane and 0 or 1,
                      text = { { "󰌌  Press a key or <CR> to open", hl = "DashboardHint" } },
                    })

                    local right = {
                      {
                        pane = 2,
                        { icon = "󰌌 ", title = "Quick Actions" },
                        { section = "keys", indent = 2, padding = 1 },
                      },
                      {
                        pane = 2,
                        { icon = " ", title = "Recent Files" },
                        { section = "recent_files", indent = 2, padding = 1, limit = 6 },
                      },
                      {
                        pane = 2,
                        { icon = " ", title = "Projects" },
                        { section = "projects", indent = 2, limit = 4 },
                      },
                    }

                    vim.list_extend(left, right)
                    return left
                  end
                '';
              }
            ];
          };
        };
      };

      highlight-colors = {
        enable = true;
        settings.render = "virtual";
      };

      colorful-winsep.enable = true;
    };

    keymaps = [
      {
        mode = "n";
        key = "zR";
        action.__raw = ''function() require("ufo").openAllFolds() end'';
        options.desc = "Open all folds";
      }
      {
        mode = "n";
        key = "zM";
        action.__raw = ''function() require("ufo").closeAllFolds() end'';
        options.desc = "Close all folds";
      }
      {
        mode = "n";
        key = "]]";
        action.__raw = ''function() Snacks.words.jump(vim.v.count1) end'';
        options.desc = "Next reference";
      }
      {
        mode = "n";
        key = "[[";
        action.__raw = ''function() Snacks.words.jump(-vim.v.count1) end'';
        options.desc = "Prev reference";
      }
      {
        mode = "n";
        key = "<leader>;";
        action.__raw = ''function() require("dropbar.api").pick() end'';
        options.desc = "Pick winbar symbol";
      }
    ];

    extraConfigLuaPost = ''
      Snacks.toggle.inlay_hints():map("<leader>ih")
      Snacks.toggle.diagnostics():map("<leader>id")
      Snacks.toggle.option("wrap", { name = "Wrap" }):map("<leader>iw")
      Snacks.toggle.indent():map("<leader>ii")
      Snacks.toggle.words():map("<leader>iW")
      Snacks.toggle({
        name = "Autoformat",
        get = function()
          return not vim.g.disable_autoformat
        end,
        set = function(state)
          vim.g.disable_autoformat = not state
        end,
      }):map("<leader>if")
    '';

    autoCmd = [
      {
        event = ["FileType" "User"];
        pattern = ["snacks_dashboard" "SnacksDashboardOpened"];
        callback.__raw = ''
          function(ev)
            local p = require("catppuccin.palettes").get_palette()
            local hl = {
              DashboardLogo1 = { fg = p.mauve },
              DashboardLogo2 = { fg = p.lavender },
              DashboardLogo3 = { fg = p.blue },
              DashboardLogo4 = { fg = p.sapphire },
              DashboardLogo5 = { fg = p.sky },
              DashboardLogo6 = { fg = p.teal },
              DashboardNixIcon = { fg = p.sapphire },
              DashboardVimIcon = { fg = p.green },
              DashboardTagline = { fg = p.subtext1 },
              DashboardDot = { fg = p.surface2 },
              DashboardDivider = { fg = p.surface1 },
              DashboardCwdIcon = { fg = p.blue },
              DashboardCwdText = { fg = p.text },
              DashboardGitIcon = { fg = p.mauve },
              DashboardGitBranch = { fg = p.lavender, bold = true },
              DashboardHint = { fg = p.overlay1, italic = true },
              DashboardBracket = { fg = p.overlay0 },
              SnacksDashboardTitle = { fg = p.lavender, bold = true },
              SnacksDashboardIcon = { fg = p.blue },
              SnacksDashboardDesc = { fg = p.text },
              SnacksDashboardKey = { fg = p.peach, bold = true },
              SnacksDashboardDir = { fg = p.overlay1 },
              SnacksDashboardFile = { fg = p.text },
              SnacksDashboardFooter = { fg = p.overlay1, italic = true },
            }
            for name, opts in pairs(hl) do
              vim.api.nvim_set_hl(0, name, opts)
            end

            local buf = vim.bo[ev.buf].filetype == "snacks_dashboard" and ev.buf or vim.api.nvim_get_current_buf()
            if vim.bo[buf].filetype == "snacks_dashboard" then
              vim.opt_local.foldcolumn = "0"
              for _, k in ipairs({ "i", "I", "a", "A", "o", "O", "c", "C", "d", "D", "x", "X", "p", "P", "u", "U", "r", "R", "s", "S" }) do
                if vim.fn.maparg(k, "n", false, true).buffer ~= 1 then
                  vim.keymap.set("n", k, "<Nop>", { buffer = buf, silent = true })
                end
              end
            end
          end
        '';
      }
    ];
  };
}
