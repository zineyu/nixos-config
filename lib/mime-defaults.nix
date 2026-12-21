{lib}: {
  app,
  types,
}: {
  enable = true;
  defaultApplications = lib.genAttrs types (_: lib.mkDefault app);
  associations.added = lib.genAttrs types (_: lib.mkDefault app);
}
