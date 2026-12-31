{config, ...}: {
  programs.nixvim = {
    # Neovim 0.12 移除了 is?/is-not? 谓词（locals 功能下线），
    # 但 nixpkgs 部分语法包（nix、javascript 等）的查询仍在使用，会报
    # "No handler for is-not?"。注册恒真/恒假 stub 兼容这些查询。
    # 副作用：被同名局部变量遮蔽的 builtins 也会高亮为 builtin（仅观感问题）。
    extraConfigLuaPre = ''
      require("vim.treesitter.query").add_predicate("is-not?", function()
        return true
      end, { force = true })
      require("vim.treesitter.query").add_predicate("is?", function()
        return false
      end, { force = true })
    '';

    plugins = {
      treesitter = {
        enable = true;
        grammarPackages = with config.programs.nixvim.plugins.treesitter.package.builtGrammars; [
          bash
          c
          cpp
          css
          diff
          dockerfile
          fish
          git_config
          git_rebase
          gitattributes
          gitcommit
          gitignore
          go
          gomod
          gosum
          html
          ini
          javascript
          jjdescription
          json
          just
          kdl
          lua
          luadoc
          make
          markdown
          markdown_inline
          nix
          python
          query
          regex
          ron
          rust
          scss
          sql
          toml
          tsx
          typescript
          typst
          vim
          vimdoc
          xml
          yaml
          zig
        ];
        settings = {
          highlight.enable = true;
          indent.enable = true;
        };
      };

      # 为 editing.nix 中的 mini.ai 提供 textobjects.scm 查询
      treesitter-textobjects.enable = true;

      treesitter-context = {
        enable = true;
        settings.max_lines = 3;
      };
    };
  };
}
