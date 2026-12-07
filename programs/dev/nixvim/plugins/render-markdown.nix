{
  # treesitter 的 markdown/markdown_inline parser 已在 treesitter.nix 中安装
  programs.nixvim.plugins.render-markdown = {
    enable = true;
    settings = {
      completions.blink.enabled = true;
    };
  };
}
