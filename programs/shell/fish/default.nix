{
  config,
  lib,
  ...
}: {
  config = {
    programs.fish = {
      enable = true;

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
        commit = "jj desc -m $(jj diff | fabric -p my_conventional_commit )";
      };

      interactiveShellInit = ''
        # fzf.fish
        set fzf_preview_dir_cmd eza --all -lh --group-directories-first --icons=auto
        fzf_configure_bindings --directory=\cf

        set -g fish_greeting '''
        fish_vi_key_bindings

        contains "$N_PREFIX/bin" $PATH; or set -a PATH "$N_PREFIX/bin"

        # SSH 登录自动接入常驻 zellij 会话：任何设备 ssh 进来即恢复现场，
        # 断线重连无缝续接。非交互 SSH（rsync/git/scp）不执行本段天然安全；
        # 已处于 zellij 内或需要普通 shell 时，用 ZELLIJ_NO_AUTO_ATTACH=1 ssh <host> 跳过。
        if set -q SSH_CONNECTION; and not set -q ZELLIJ; and not set -q ZELLIJ_NO_AUTO_ATTACH; and command -q zellij
          exec zellij attach --create main
        end
      '';

      functions = {
        conda = ''
          echo "Lazy loading conda upon first invocation..."
          functions --erase conda
          set -l CONDA_PATH /data/miniconda3/bin/conda $HOME/miniconda3/bin/conda
          for conda_path in $CONDA_PATH
            if test -f $conda_path
              echo "Using Conda installation found in $conda_path"
              eval $conda_path "shell.fish" hook | source
              conda $argv
              return
            end
          end
          echo "No conda installation found in $CONDA_PATH"
        '';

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
      GO111MODULE = "auto";
      EDITOR = "nvim";
      N_PREFIX = "$HOME/n";
      PNPM_HOME = "${config.home.homeDirectory}/.local/share/pnpm";
    };

    home.sessionPath = [
      "$PNPM_HOME"
      "$HOME/.local/bin"
      "$HOME/flutter/bin"
      "/usr/local/go/bin"
      "/opt/flutter/bin"
      "/opt/stepai/earth/cmd"
      "/opt/miniconda3/condabin"
    ];

    # Static fish configuration that is not yet expressible through Home Manager's
    # native options: third-party plugin files, themes, and universal variables.
    xdg.configFile = {
      "fish/completions" = {
        source = ./config/completions;
        recursive = true;
      };
      "fish/conf.d" = {
        source = ./config/conf.d;
        recursive = true;
      };
      "fish/functions" = {
        source = ./config/functions;
        recursive = true;
      };
      "fish/themes" = {
        source = ./config/themes;
        recursive = true;
      };
      "fish/fish_plugins".source = ./config/fish_plugins;
    };

    # fish_variables 里是 universal variable（fisher 的插件清单、路径等），fish
    # 运行时需要写它；链到 store 会让 set -U / fish_add_path 直接失败。首次部署
    # 复制一份可写副本，之后由 fish 自己维护。
    home.activation.fishVariables = lib.hm.dag.entryAfter ["linkGeneration"] ''
      target="$HOME/.config/fish/fish_variables"
      if [ -L "$target" ]; then
        run rm -f "$target"
      fi
      if [ ! -e "$target" ]; then
        run cp ${./config/fish_variables} "$target"
        run chmod u+w "$target"
      fi
    '';
  };
}
