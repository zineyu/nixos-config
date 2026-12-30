{
  programs.nixvim.plugins = {
    blink-cmp = {
      enable = true;
      settings = {
        keymap.preset = "super-tab";

        completion = {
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
