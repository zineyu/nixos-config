{
  host,
  lib,
  pkgs,
  ...
}: let
  wslClipboard = pkgs.callPackage ../win32yank/package.nix {};
  clipboardExe = "${wslClipboard}/bin/win32yank.exe";
in {
  programs.nixvim = {
    clipboard = {
      register = "unnamedplus";
      providers.wl-copy.enable = host.platform.linux && !host.platform.wsl;
    };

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
        integrations = {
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
          snacks.enabled = true;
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
      ignorecase = true;
      smartcase = true;

      undofile = true;
      inccommand = "split";
      scrolloff = 8;
      splitbelow = true;
      splitright = true;
      timeoutlen = 300;
      updatetime = 250;
      confirm = true;
    };
  };

  home.packages = lib.mkIf host.platform.wsl [wslClipboard];
}
