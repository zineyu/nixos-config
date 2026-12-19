# 大部分 LSP server 二进制由各项目的 devenv.nix 提供（devShell 进入后进入 PATH），
# package = null 表示不通过 nixvim 安装二进制；server 不在 PATH 时 lspconfig 不会启动，
# 无副作用。例外是 nixd：本仓库自身的 Nix 代码要在任何目录下都能补全，
# 因此由 nixvim 直接装进 User Environment。
{
  config,
  host,
  hostname,
  pkgs,
  ...
}: {
  programs.nixvim.plugins.lsp = {
    enable = true;
    # 全局启用 inlay hints（需要 server 支持，如 nil_ls/nixd、lua_ls 均支持）
    inlayHints = true;
    servers = {
      # devenv 的 languages.nix 默认提供 nil，nixd 则覆盖手动安装 nixd 的项目
      nil_ls = {
        enable = true;
        package = null;
      };
      # nixd 支持的 options 补全靠 settings 传入：nixd 从 2.x 起不再读 .nixd.json，
      # 配置只能走 LSP 的 workspace/configuration。
      # 表达式由 nixd 求值，`./.` 指的是本文件所在目录（store 里的 plugins/），
      # 不是 flake 根；这里写用户家目录下的仓库检出路径。
      nixd = {
        enable = true;
        package = pkgs.nixd;
        settings.nixd = {
          nixpkgs.expr = "import (builtins.getFlake \"${config.home.homeDirectory}/nixos-config\").inputs.nixpkgs { }";
          # 本仓库的 Home Manager 走 sharedModules 集成，因此 HM 选项也在对应主机的
          # options 树里，无需单独命名空间；Darwin 指向 darwinConfigurations。
          options =
            if host.platform.darwin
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
      # 下面几个的二进制同样由 devenv 的 languages.<lang> 提供。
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
