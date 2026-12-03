# 在终端里定位、查看与查询文件内容：查找（fd/ripgrep/fzf）、浏览（eza/tree/bat）、
# 结构化查询（jq/yq/jless）。四类经常连着用，因此合成一个模块。
{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      # 查找
      fd
      fzf
      ripgrep
      # 浏览
      bat
      eza
      tree
      # 结构化查询
      jless
      jq
      yq-go # 命令名是 yq
    ];
  };
}
