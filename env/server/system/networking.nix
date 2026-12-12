{
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      22
      # nginx + ACME
      80
      443
    ];
  };
}
