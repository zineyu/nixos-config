{
  programs.nixvim = {
    opts = {
      cursorline = true;
      # Neovim 0.11+ 全局浮窗圆角（补全菜单、hover、which-key 等均生效）
      winborder = "rounded";
      # nvim-ufo 推荐的折叠选项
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
      # 缩进参考线 + 当前作用域高亮（scope 依赖 treesitter）
      indent-blankline = {
        enable = true;
        settings = {
          indent.char = "▏";
          scope = {
            enabled = true;
            show_start = false;
            show_end = false;
          };
        };
      };

      rainbow-delimiters.enable = true;

      # 折叠增强：treesitter 提供折叠范围，折叠处显示行数预览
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
        settings.dashboard = {
          enabled = true;
          width = 48;
          pane_gap = 6;
          formats = {
            # 快捷键渲染为键帽样式 [e]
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
                action = "<cmd>Telescope find_files<cr>";
              }
              {
                icon = "󰈬 ";
                key = "g";
                desc = "Live Grep";
                action = "<cmd>Telescope live_grep<cr>";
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
                action = "<cmd>Telescope buffers<cr>";
              }
              {
                icon = "󰄬 ";
                key = "t";
                desc = "Find TODOs";
                action = "<cmd>TodoTelescope<cr>";
              }
              {
                icon = "󰋖 ";
                key = "?";
                desc = "Help Tags";
                action = "<cmd>Telescope help_tags<cr>";
              }
              {
                icon = "󰗼 ";
                key = "q";
                desc = "Quit";
                action = ":qa";
              }
            ];
          };
          # 左栏放渐变 NIXVIM 标志与当前工作区信息，右栏放分组操作与列表；
          # 窄终端下 snacks 自动将两栏纵向堆叠。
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

                  -- 读取当前工作目录与 git 分支（纯 Lua 读 .git/HEAD，无子进程开销）
                  local cwd = vim.uv.cwd() or ""
                  local short_cwd = vim.fn.fnamemodify(cwd, ":~")
                  if #short_cwd > 32 then
                    short_cwd = vim.fn.pathshorten(short_cwd)
                  end

                  local branch = nil
                  local dir = cwd
                  while dir and dir ~= "" do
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
                  -- 双栏时用等宽空白行把左栏视觉居中，避免 snacks top-padding 造成右栏前几行左偏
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

      # 颜色代码内联显示色块（#ff6600、rgb(...) 等）
      highlight-colors = {
        enable = true;
        # 色值前显示小色块，不遮挡文字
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
    ];

    autoCmd = [
      {
        event = ["FileType" "User"];
        pattern = ["snacks_dashboard" "SnacksDashboardOpened"];
        callback.__raw = ''
          function(ev)
            -- 为自定义启动页高亮组注入与 Catppuccin Macchiato 协调的配色
            local hl = {
              DashboardLogo1 = { fg = "#c6a0f6" },
              DashboardLogo2 = { fg = "#b7bdf8" },
              DashboardLogo3 = { fg = "#8aadf4" },
              DashboardLogo4 = { fg = "#7dc4e4" },
              DashboardLogo5 = { fg = "#91d7e3" },
              DashboardLogo6 = { fg = "#8bd5ca" },
              DashboardNixIcon = { fg = "#7dc4e4" },
              DashboardVimIcon = { fg = "#a6da95" },
              DashboardTagline = { fg = "#b8c0e0" },
              DashboardDot = { fg = "#5b6078" },
              DashboardDivider = { fg = "#494d64" },
              DashboardCwdIcon = { fg = "#8aadf4" },
              DashboardCwdText = { fg = "#cad3f5" },
              DashboardGitIcon = { fg = "#c6a0f6" },
              DashboardGitBranch = { fg = "#b7bdf8", bold = true },
              DashboardHint = { fg = "#8087a2", italic = true },
              DashboardBracket = { fg = "#6e738d" },
              SnacksDashboardTitle = { fg = "#b7bdf8", bold = true },
              SnacksDashboardIcon = { fg = "#8aadf4" },
              SnacksDashboardDesc = { fg = "#cad3f5" },
              SnacksDashboardKey = { fg = "#f5a97f", bold = true },
              SnacksDashboardDir = { fg = "#8087a2" },
              SnacksDashboardFile = { fg = "#cad3f5" },
              SnacksDashboardFooter = { fg = "#8087a2", italic = true },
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
