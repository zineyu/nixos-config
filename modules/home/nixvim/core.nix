{
  lib,
  osConfig ? {},
  pkgs,
  ...
}: let
  isWsl = osConfig.wsl.enable or false;
  inherit (pkgs.stdenv.hostPlatform) isLinux;

  # WSL：WSLg 的剪贴板通道（wl-copy）在 Windows 侧时常失效，改为直接调用 Windows 程序
  # win32yank.exe 读写宿主剪贴板。
  wslClipboard = pkgs.callPackage ../../../pkgs/win32yank/package.nix {};
  clipboardExe = "${wslClipboard}/bin/win32yank.exe";
in {
  programs.nixvim = {
    enableMan = false;
    nixpkgs.useGlobalPackages = true;

    clipboard = {
      register = "unnamedplus";
      providers.wl-copy.enable = isLinux && !isWsl;
    };

    extraConfigLua = lib.mkIf isWsl ''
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

  home.packages = lib.mkIf isWsl [wslClipboard];
}
