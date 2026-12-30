{
  programs.nixvim.plugins.edgy = {
    enable = true;
    settings = {
      animate.enabled = false;
      exit_when_last = true;
      bottom = [
        {
          title = "Trouble";
          ft = "trouble";
        }
      ];
    };
  };
}
