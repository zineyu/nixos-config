{
  extraLibs,
  host,
  lib,
  ...
}: {
  # lint-allow-imports-gate: scanPaths 子树作为一个整体门控；叶子模块（nginx、
  # postgresql 等）互相依赖同一组 server 选项，逐叶子门控只会把同一个 gate 抄 12 遍。
  imports = lib.optionals host.form.server (extraLibs.scanPaths ./.);
}
