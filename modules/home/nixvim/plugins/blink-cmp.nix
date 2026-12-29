{
  programs.nixvim.plugins = {
    blink-cmp = {
      enable = true;
      settings = {
        # super-tab preset: Tab 确认/跳转占位符，S-Tab 反向跳转，<C-n>/<C-p> 选择，<C-Space> 打开菜单
        keymap.preset = "super-tab";

        completion = {
          # snippet 激活时不自动弹出菜单，避免按 Tab 跳转占位符时误 accept 补全项
          trigger.show_in_snippet = false;
          accept.auto_brackets.enabled = true;
          documentation = {
            auto_show = true;
            auto_show_delay_ms = 200;
          };
          menu.draw.treesitter = ["lsp"];
          ghost_text.enabled = false;
        };

        signature.enabled = true;

        # 使用 Neovim 内置 vim.snippet + blink.cmp 原生 friendly-snippets 支持，
        # 避免 LuaSnip 的 mark.lua:136 extmark col 越界报错
        snippets.preset = "default";

        sources.default = [
          "lsp"
          "path"
          "snippets"
          "buffer"
        ];

        fuzzy.implementation = "prefer_rust_with_warning";
      };
    };

    friendly-snippets.enable = true;
  };
}
