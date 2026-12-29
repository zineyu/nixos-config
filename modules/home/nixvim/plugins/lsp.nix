# 大部分 LSP server 二进制由各项目的 devenv.nix 提供（devShell 进入后进入 PATH），
# package = null 表示不通过 nixvim 安装二进制；例外是 nixd。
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
      key = "<leader>ih";
      action.__raw = "function() vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled()) end";
      options.desc = "Toggle inlay hints";
    }
  ];
}
