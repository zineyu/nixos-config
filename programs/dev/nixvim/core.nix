{
  host,
  lib,
  pkgs,
  ...
}: let
  # WSL：WSLg 的剪贴板通道（wl-copy）在 Windows 侧时常失效，改为直接调用 Windows 程序
  # win32yank.exe 读写宿主剪贴板。配方在 pkgs/win32yank/，产物是交叉编译出的
  # Windows PE，由 WSL interop 直接执行。
  wslClipboard = pkgs.callPackage ../../../pkgs/win32yank/package.nix {};
  clipboardExe = "${wslClipboard}/bin/win32yank.exe";
in {
  programs.nixvim = {
    # 剪贴板：与宿主同步。Linux 桌面走 wl-copy（Wayland），WSL 走 win32yank.exe。
    # 注意：这是 nixvim 顶层选项，放在 opts 里会被静默丢弃
    clipboard = {
      register = "unnamedplus";
      providers.wl-copy.enable = host.platform.linux && !host.platform.wsl;
    };

    # g:clipboard 优先于 provider 自动探测：-i 写入 Windows 剪贴板，-o 读出。
    extraConfigLua = lib.mkIf host.platform.wsl ''
      vim.g.clipboard = {
        name = "win32yank",
        copy = {
          ["+"] = { "${clipboardExe}", "-i" },
          ["*"] = { "${clipboardExe}", "-i" },
        },
        paste = {
          ["+"] = { "${clipboardExe}", "-o" },
          ["*"] = { "${clipboardExe}", "-o" },
        },
      }
    '';

    globals = {
      mapleader = " ";
      maplocalleader = " ";
    };

    colorschemes.catppuccin = {
      enable = true;
      settings = {
        flavour = "macchiato";
        # 为已装插件启用配色集成，统一视觉风格
        integrations = {
          alpha = true;
          blink_cmp = true;
          bufferline = true;
          gitsigns = true;
          illuminate.enabled = true;
          indent_blankline.enabled = true;
          lsp_saga = true;
          mini.enabled = true;
          neotree = true;
          noice = true;
          notify = true;
          rainbow_delimiters = true;
          render_markdown = true;
          telescope.enabled = true;
          treesitter = true;
          treesitter_context = true;
          trouble = true;
          ufo = true;
          which_key = true;
        };
      };
    };
    plugins = {
      lualine.enable = true;
    };

    opts = {
      tabstop = 4;
      shiftwidth = 4;
      softtabstop = 4;
      expandtab = true;
      number = true;
      relativenumber = true;
      termguicolors = true;
      laststatus = 3;
      hlsearch = false;
      # 搜索忽略大小写，除非模式中含大写字母（smartcase 依赖 ignorecase）
      ignorecase = true;
      smartcase = true;

      # 持久化撤销历史：重开文件仍可撤销
      undofile = true;
      # :%s 替换时在底部窗口实时预览
      inccommand = "split";
      # 光标距屏幕边缘保留上下文
      scrolloff = 8;
      # 新 split 往右/下开
      splitbelow = true;
      splitright = true;
      # 快捷键序列/光标事件响应更快
      timeoutlen = 300;
      updatetime = 250;
      # 未保存退出时弹确认框而非报错
      confirm = true;
    };
  };

  # exe 也放进 user profile：`echo hi | win32yank.exe -i` 之类的管道用法不必进 nvim。
  # （nixvim 的 extraPackages 只进 nvim 进程的 PATH，不进 user profile。）
  home.packages = lib.mkIf host.platform.wsl [wslClipboard];
}
