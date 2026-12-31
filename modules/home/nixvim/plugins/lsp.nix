{
  config,
  osConfig ? {},
  pkgs,
  ...
}: let
  hostname = osConfig.networking.hostName or "tianxuan";
in {
  programs.nixvim.plugins.lsp = {
    enable = true;
    inlayHints = true;
    onAttach = ''
      if client.name == "ruff" then
        client.server_capabilities.hoverProvider = false
      end
    '';
    servers = {
      nixd = {
        enable = true;
        package = pkgs.nixd;
        settings = {
          nixpkgs.expr = "import (builtins.getFlake \"${config.home.homeDirectory}/nixos-config\").inputs.nixpkgs { }";
          options =
            if pkgs.stdenv.hostPlatform.isDarwin
            then {
              nix-darwin.expr = "(builtins.getFlake \"${config.home.homeDirectory}/nixos-config\").darwinConfigurations.${hostname}.options";
            }
            else {
              nixos.expr = "(builtins.getFlake \"${config.home.homeDirectory}/nixos-config\").nixosConfigurations.${hostname}.options";
            };
        };
      };
      lua_ls = {
        enable = true;
        package = null;
      };
      rust_analyzer = {
        enable = true;
        package = null;
        installRustc = false;
        installCargo = false;
      };
      basedpyright = {
        enable = true;
        package = null;
      };
      ruff = {
        enable = true;
        package = null;
      };
      clangd = {
        enable = true;
        package = null;
      };
      gopls = {
        enable = true;
        package = null;
      };
      ts_ls = {
        enable = true;
        package = null;
      };
      zls = {
        enable = true;
        package = null;
      };
    };
  };

  programs.nixvim.keymaps = [
    {
      mode = "n";
      key = "K";
      action.__raw = "function() vim.lsp.buf.hover() end";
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
              if vim.bo[0].filetype ~= "rust" then
                return d.message
              end
              return d.message:find("\n`$") and d.message:gsub("\n`$", "`") or d.message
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
      action.__raw = "function() Snacks.picker.lsp_definitions() end";
      options.desc = "Goto definition";
    }
    {
      mode = "n";
      key = "gD";
      action.__raw = "function() Snacks.picker.lsp_declarations() end";
      options.desc = "Goto declaration";
    }
    {
      mode = "n";
      key = "grr";
      action.__raw = "function() Snacks.picker.lsp_references() end";
      options.desc = "References";
    }
    {
      mode = "n";
      key = "gI";
      action.__raw = "function() Snacks.picker.lsp_implementations() end";
      options.desc = "Goto implementation";
    }
    {
      mode = "n";
      key = "gy";
      action.__raw = "function() Snacks.picker.lsp_type_definitions() end";
      options.desc = "Goto type definition";
    }
    {
      mode = [
        "n"
        "v"
      ];
      key = "<leader>ca";
      action.__raw = "function() vim.lsp.buf.code_action() end";
      options.desc = "Code action";
    }
    {
      mode = "n";
      key = "<leader>rn";
      action.__raw = "function() vim.lsp.buf.rename() end";
      options.desc = "Rename";
    }
  ];
}
