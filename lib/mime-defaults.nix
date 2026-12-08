# 一个应用接管一组 mime 类型时，`xdg.mimeApps` 的两张表要写同样的内容：
# `defaultApplications` 决定双击打开的默认程序，`associations.added` 让只读
# Added Associations 的桌面环境也看到这条映射。
#
# 这里把「一个应用 + 一组 mime 类型」展开成那两张表，unit 里只剩数据：
#   xdg.mimeApps = extraLibs.mimeDefaults {
#     app = "imv.desktop";
#     types = ["image/png" "image/jpeg"];
#   };
{lib}: {
  # .desktop 文件名，不是包名。
  app,
  # 该应用接管的 mime 类型列表。
  types,
}: {
  enable = true;
  defaultApplications = lib.genAttrs types (_: lib.mkDefault app);
  associations.added = lib.genAttrs types (_: lib.mkDefault app);
}
