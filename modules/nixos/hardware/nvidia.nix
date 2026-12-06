# NVIDIA 驱动与双显卡 PRIME offload。
#
# 广播-门控：被 modules/nixos/default.nix 无条件导入，只有 facts 里列出 nvidia 显卡的
# host 生效。驱动选择（videoDrivers）与 hardware.nvidia 参数都按同一个硬件事实门控：
# 把 videoDrivers 放在 desktop（gui 标签）里会让没有 NVIDIA 显卡的 gui host 也拉进
# nvidia 驱动程序，而 gui 标签描述的是"有没有图形会话"，不是"装了什么显卡"。
#
# facts.gpu.prime 是可选事实：只有双显卡机器才写它。单卡 NVIDIA host 不写 prime 时
# 仍然启用驱动，只是不开启 offload。iGPU 的总线 id 字段名跟 nixpkgs 选项走：
# Intel iGPU 写 intelBusId，AMD APU 写 amdgpuBusId。nixpkgs 用"有没有 intelBusId"
# 决定 iGPU 走 modesetting 还是 amdgpu，写错不会报错，只会静静选错驱动。
{
  config,
  host,
  lib,
  ...
}: let
  hasNvidia = lib.elem "nvidia" host.facts.gpu.vendors;
  prime = host.facts.gpu.prime or null;
in {
  config = lib.mkIf hasNvidia (lib.mkMerge [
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
        # 两个 iGPU 字段二选一，与 nixpkgs 的断言一致（不能同时是 Intel 和 AMD）。
        // lib.optionalAttrs (prime ? intelBusId) {inherit (prime) intelBusId;}
        // lib.optionalAttrs (prime ? amdgpuBusId) {inherit (prime) amdgpuBusId;};
    })
  ]);
}
