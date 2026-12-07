# Host Inventory：hostname → 这台机器的差异。字段含义、轴与“新增主机”的流程见
# AGENTS.md 与 GLOSSARY.md；主机名的唯一来源就是这里的 attr key。
{
  tianxuan = {
    system = "x86_64-linux";
    platform = "nixos";
    form = "pc";
    profile = "personal";
    homeStateVersion = "26.05";
    userEnvironment = true;

    facts = {
      # 双显卡（AMD APU + NVIDIA）；bus id 的字段名跟 nixpkgs 选项走，
      # 说明见 modules/nixos/hardware/nvidia.nix。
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

    tags = [
      "gui"
    ];
  };

  aliyun-01 = {
    system = "x86_64-linux";
    platform = "nixos";
    form = "server";
    profile = "personal";

    facts = {
      gpu.vendors = [];
    };

    tags = [
    ];
    deploy = {
      enable = true;
      hostname = "aliyun-01";
      sshUser = "root";
    };
  };

  macbook-air-01 = {
    system = "aarch64-darwin";
    platform = "darwin";
    form = "pc";
    profile = "personal";
    homeStateVersion = "26.05";
    userEnvironment = true;

    facts = {
      gpu.vendors = ["apple"];
    };

    tags = [
      "gui"
    ];
  };

  work-hp-laptop = {
    system = "x86_64-linux";
    platform = "wsl";
    form = "pc";
    profile = "work";
    homeStateVersion = "26.05";
    userEnvironment = true;

    facts = {
      gpu.vendors = [];
    };

    tags = [];
  };
}
