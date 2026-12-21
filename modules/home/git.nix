{
  vars,
  pkgs,
  ...
}: {
  config = {
    # LFS filter 与 customtransfer 指向的二进制必须在 PATH 里：`filter "lfs"`
    # 带 required = true，缺 git-lfs 时带 LFS 指针的仓库会在 add/checkout 阶段
    # 直接失败，而不是降级成警告。
    home.packages = with pkgs; [
      git-lfs
      git-xet
    ];

    programs.git = {
      enable = true;
      settings = {
        user = {
          email = vars.git.email;
          name = vars.git.name;
          signingKey = "23D4E0D603C3F90E";
        };

        core.editor = "nvim";

        commit.gpgSign = true;
        tag.gpgSign = true;
        init.defaultBranch = "main";
        push.autoSetupRemote = true;
        pull.rebase = true;
        safe.directory = "*";
        lfs.concurrenttransfers = 3;

        alias = {
          st = "status";
          co = "checkout";
          ci = "commit -s -S";
          br = "branch";
          lg = "log --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit";
          lgn = "lg -n";
        };

        "lfs \"customtransfer.xet\"" = {
          path = "git-xet";
          args = "transfer";
          concurrent = true;
        };

        "filter \"lfs\"" = {
          clean = "git-lfs clean -- %f";
          smudge = "git-lfs smudge -- %f";
          process = "git-lfs filter-process";
          required = true;
        };
      };
    };
  };
}
