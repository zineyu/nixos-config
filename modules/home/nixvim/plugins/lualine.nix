{
  programs.nixvim.plugins.lualine = {
    enable = true;
    settings = {
      options = {
        theme = "catppuccin-nvim";
        globalstatus = true;
        component_separators = {
          left = "│";
          right = "│";
        };
        section_separators = {
          left = "";
          right = "";
        };
        disabled_filetypes.statusline = ["snacks_dashboard"];
      };
      sections = {
        lualine_a = ["mode"];
        lualine_b = [
          "diff"
          "diagnostics"
        ];
        lualine_c = [
          {
            __unkeyed-1 = "filename";
            path = 1;
          }
        ];
        lualine_x = [
          {
            __unkeyed-1.__raw = ''
              function()
                local reg = vim.fn.reg_recording()
                return reg ~= "" and ("@" .. reg) or ""
              end
            '';
            color.fg = "#f5a97f";
          }
          {
            __unkeyed-1.__raw = ''
              function()
                local clients = vim.lsp.get_clients({ bufnr = 0 })
                if #clients == 0 then
                  return ""
                end
                local names = vim.tbl_map(function(c)
                  return c.name
                end, clients)
                return "  " .. table.concat(names, ", ")
              end
            '';
          }
          "filetype"
        ];
        lualine_y = ["progress"];
        lualine_z = ["location"];
      };
    };
  };
}
