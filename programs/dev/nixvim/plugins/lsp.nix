# 大部分 LSP server 二进制由各项目的 devenv.nix 提供（devShell 进入后进入 PATH），
# package = null 表示不通过 nixvim 安装二进制；server 不在 PATH 时 lspconfig 不会启动，
# 无副作用。例外是 nixd：本仓库自身的 Nix 代码要在任何目录下都能补全，
# 因此由 nixvim 直接装进 User Environment。
{pkgs, ...}: {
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
      nixd = {
        enable = true;
        package = pkgs.nixd;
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
