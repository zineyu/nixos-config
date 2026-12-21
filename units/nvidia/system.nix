# iGPU 的总线 id 字段名跟 nixpkgs 选项走：Intel iGPU 写 intelBusId，AMD APU 写 amdgpuBusId。
# nixpkgs 用"有没有 intelBusId"决定 iGPU 走 modesetting 还是 amdgpu，写错不会报错，只会静静选错驱动。
{
  config,
  host,
  lib,
  ...
}: let
  prime = host.facts.gpu.prime or null;
in {
  config = lib.mkMerge [
    {
      services.xserver.videoDrivers = ["nvidia"];

      hardware.nvidia = {
        open = false;
        modesetting.enable = true;
        powerManagement.enable = true;
        nvidiaSettings = true;
        package = config.boot.kernelPackages.nvidiaPackages.stable;
      };
    }

    (lib.mkIf (prime != null) {
      hardware.nvidia.prime =
        {
          offload.enable = true;
          inherit (prime) nvidiaBusId;
        }
        // lib.optionalAttrs (prime ? intelBusId) {inherit (prime) intelBusId;}
        // lib.optionalAttrs (prime ? amdgpuBusId) {inherit (prime) amdgpuBusId;};
    })
  ];
}
