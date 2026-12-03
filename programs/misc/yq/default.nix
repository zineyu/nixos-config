{pkgs, ...}: {
  config = {
    # yq-go 是可移植的 YAML 处理器，命令名仍是 yq（jq 的 YAML 对位）。
    home.packages = [pkgs.yq-go];
  };
}
