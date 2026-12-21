{
  programs.nixvim.plugins.which-key = {
    enable = true;
    settings = {
      preset = "modern";
      delay = 300;
      spec = [
        {
          __unkeyed-1 = "<leader>c";
          group = "Code";
        }
        {
          __unkeyed-1 = "<leader>r";
          group = "Refactor";
        }
        {
          __unkeyed-1 = "<leader>i";
          group = "Interface";
        }
        {
          __unkeyed-1 = "<leader>f";
          group = "Find";
        }
        {
          __unkeyed-1 = "<leader>x";
          group = "Trouble";
        }
        {
          __unkeyed-1 = "<leader>b";
          group = "Buffer";
        }
      ];
    };
  };
}
