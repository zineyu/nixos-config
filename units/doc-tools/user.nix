# 文档链路：渲染（glow 读 markdown）、转换（pandoc）、生成站点（hugo）、
# 处理图片（imagemagick）。都是「把一种文档格式变成另一种」的工具。
{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      glow
      hugo
      imagemagick
      pandoc
      d2
    ];
  };
}
