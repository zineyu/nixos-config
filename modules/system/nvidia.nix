# NVIDIA 驱动。双显卡 PRIME Bus ID 属于具体机器硬件事实，直接在对应主机配置中设置
# hardware.nvidia.prime。
{config, ...}: {
  services.xserver.videoDrivers = ["nvidia"];

  hardware.nvidia = {
    open = false;
    modesetting.enable = true;
    powerManagement.enable = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
}
