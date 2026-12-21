{
  extraLibs,
  pkgs,
  ...
}: {
  config = {
    home.packages = [pkgs.zathura];

    xdg.mimeApps = extraLibs.mimeDefaults {
      app = "org.pwmt.zathura.desktop";
      types = ["application/pdf"];
    };
  };
}
