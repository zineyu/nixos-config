{pkgs, ...}: {
  config = {
    home.packages = with pkgs; [
      fd
      fzf
      ripgrep
      bat
      eza
      tree
      jless
      jq
      yq-go
      duckdb
    ];
  };
}
