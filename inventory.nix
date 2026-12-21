{
  tianxuan = {
    system = "x86_64-linux";
    platform = "nixos";
    homeStateVersion = "26.05";
    userEnvironment = true;

    facts = {
      gpu = {
        vendors = [
          "amd"
          "nvidia"
        ];
        prime = {
          amdgpuBusId = "PCI:66:0:0";
          nvidiaBusId = "PCI:1:0:0";
        };
      };
    };
  };

  aliyun-01 = {
    system = "x86_64-linux";
    platform = "nixos";

    facts = {
      gpu.vendors = [];
    };
  };

  macbook-air-01 = {
    system = "aarch64-darwin";
    platform = "darwin";
    homeStateVersion = "26.05";
    userEnvironment = true;

    facts = {
      gpu.vendors = ["apple"];
    };
  };

  work-hp-laptop = {
    system = "x86_64-linux";
    platform = "wsl";
    homeStateVersion = "26.05";
    userEnvironment = true;

    facts = {
      gpu.vendors = [];
    };
  };
}
