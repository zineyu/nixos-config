{
  config,
  pkgs,
  ...
}: {
  config = {
    programs.fish = {
      enable = true;

      plugins = [
        {
          name = "fzf-fish";
          inherit (pkgs.fishPlugins.fzf-fish) src;
        }
      ];

      shellAliases = {
        cl = "clear";
        ls = "eza --group-directories-first --icons=auto";
        ll = "ls -lh";
        lsa = "ls -a";
        lt = "eza --tree --level=2 --long --icons --git";
        lta = "lt -a";
        ff = "fzf --preview 'bat --style=numbers --color=always {}'";
        ".." = "cd ..";
        "..." = "cd ../..";
        "...." = "cd ../../..";
        vi = "nvim";
        vim = "nvim";
        commit = "jj desc -m $(jj diff | fabric -p my_conventional_commit )";
      };

      interactiveShellInit = ''
        set fzf_preview_dir_cmd eza --all -lh --group-directories-first --icons=auto
        fzf_configure_bindings --directory=\cf

        set -g fish_greeting '''
        fish_vi_key_bindings

        if set -q SSH_CONNECTION; and not set -q ZELLIJ; and not set -q ZELLIJ_NO_AUTO_ATTACH; and command -q zellij
          exec zellij attach --create main
        end
      '';

      functions = {
        y = ''
          set tmp (mktemp -t "yazi-cwd.XXXXXX")
          command yazi $argv --cwd-file="$tmp"
          if read -z cwd <"$tmp"; and [ "$cwd" != "$PWD" ]; and test -d "$cwd"
            builtin cd -- "$cwd"
          end
          rm -f -- "$tmp"
        '';
      };
    };

    home.sessionVariables = {
      TERM = "xterm-256color";
      EDITOR = "nvim";
      VISUAL = "nvim";
      PNPM_HOME = "${config.home.homeDirectory}/.local/share/pnpm";
    };

    home.sessionPath = [
      "$PNPM_HOME"
      "$HOME/.local/bin"
    ];
  };
}
