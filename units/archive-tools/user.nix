# 归档与压缩：unzip/zip 处理 zip，pigz 是并行 gzip。
{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      pigz
      unzip
      zip
    ];
  };
}
