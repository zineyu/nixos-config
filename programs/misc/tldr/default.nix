{pkgs, ...}: {
  config = {
    # tealdeer 是 tldr 的 Rust 客户端，命令名 tldr。
    home.packages = [pkgs.tealdeer];
  };
}
