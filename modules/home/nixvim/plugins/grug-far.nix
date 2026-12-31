{
  programs.nixvim = {
    plugins.grug-far = {
      enable = true;
      settings = {
        transient = true;
        engines.ripgrep.showReplaceDiff = true;
      };
    };

    keymaps = [
      {
        mode = [
          "n"
          "x"
        ];
        key = "<leader>sr";
        action.__raw = ''function() require("grug-far").open({ prefills = { search = vim.fn.expand("<cword>") } }) end'';
        options.desc = "Search and replace";
      }
      {
        mode = "n";
        key = "<leader>sR";
        action.__raw = ''function() require("grug-far").open() end'';
        options.desc = "Search and replace (empty)";
      }
      {
        mode = "n";
        key = "<leader>sa";
        action.__raw = ''function() require("grug-far").open({ engine = "astgrep" }) end'';
        options.desc = "Search and replace (ast-grep)";
      }
      {
        mode = "n";
        key = "<leader>sf";
        action.__raw = ''function() require("grug-far").open({ prefills = { paths = vim.fn.expand("%") } }) end'';
        options.desc = "Search and replace in current file";
      }
    ];
  };
}
