# 这台机器启用的 unit：列出即启用。
#
# 每个名字对应 units/<name>/ 下的层文件：user.nix 进 Home Manager，
# system.nix 进 NixOS，darwin.nix 进 nix-darwin；存在哪个就导入哪个，
# 不存在就跳过。包定义（package.nix）不是模块，由引用它的模块按路径调用，
# 不出现在这个列表里。
[
  "antigravity-cli"
  "archive-tools"
  "ast-grep"
  "atuin"
  "bash"
  "bitwarden-cli"
  "buf"
  "codegraph"
  "curl"
  "devenv"
  "difftastic"
  "doc-tools"
  "dsh"
  "fabric"
  "fish"
  "git"
  "github-cli"
  "gnupg"
  "jj"
  "jj-bond"
  "just"
  "lazygit"
  "media-tools"
  "nh"
  "nixvim"
  "pi"
  "sops"
  "ssh"
  "starship"
  "system-tools"
  "text-tools"
  "tldr"
  "trash-cli"
  "yazi"
  "zellij"
  "zoxide"
]
