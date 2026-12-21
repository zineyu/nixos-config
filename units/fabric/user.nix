{pkgs, ...}: {
  config = {
    home.packages = [pkgs.fabric-ai];

    xdg.configFile = {
      "fabric/patterns/my_conventional_commit/system.md".source =
        ./patterns/my_conventional_commit/system.md;
      "fabric/patterns/my_pr_description/system.md".source = ./patterns/my_pr_description/system.md;
      "fabric/patterns/my_branch_name/system.md".source = ./patterns/my_branch_name/system.md;
      "fabric/patterns/my_pr_bundle/system.md".source = ./patterns/my_pr_bundle/system.md;
    };
  };
}
