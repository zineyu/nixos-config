{
  programs.nixvim = {
    plugins.jj = {
      enable = true;
      settings = {
        picker.snacks = {};
        diff.backend = "native";
      };
    };

    keymaps = [
      {
        mode = "n";
        key = "<leader>jl";
        action.__raw = ''function() require("jj.cmd").log() end'';
        options.desc = "JJ log";
      }
      {
        mode = "n";
        key = "<leader>js";
        action.__raw = ''function() require("jj.cmd").status() end'';
        options.desc = "JJ status";
      }
      {
        mode = "n";
        key = "<leader>jp";
        action.__raw = ''function() require("jj.picker").status() end'';
        options.desc = "JJ status (picker)";
      }
      {
        mode = "n";
        key = "<leader>jh";
        action.__raw = ''function() require("jj.picker").file_history() end'';
        options.desc = "JJ file history";
      }
      {
        mode = "n";
        key = "<leader>jc";
        action.__raw = ''function() require("jj.picker").conflict_sections() end'';
        options.desc = "JJ conflicts";
      }
      {
        mode = "n";
        key = "<leader>jd";
        action.__raw = ''function() require("jj.cmd").describe() end'';
        options.desc = "JJ describe";
      }
      {
        mode = "n";
        key = "<leader>jn";
        action.__raw = ''function() require("jj.cmd").new() end'';
        options.desc = "JJ new change";
      }
      {
        mode = "n";
        key = "<leader>jq";
        action.__raw = ''function() require("jj.cmd").squash() end'';
        options.desc = "JJ squash";
      }
      {
        mode = "n";
        key = "<leader>jf";
        action.__raw = ''function() require("jj.diff").diff_current() end'';
        options.desc = "JJ diff current file";
      }
      {
        mode = "n";
        key = "<leader>ja";
        action.__raw = ''function() require("jj.annotate").file() end'';
        options.desc = "JJ annotate file";
      }
      {
        mode = "n";
        key = "<leader>ju";
        action.__raw = ''function() require("jj.cmd").undo() end'';
        options.desc = "JJ undo";
      }
    ];
  };
}
