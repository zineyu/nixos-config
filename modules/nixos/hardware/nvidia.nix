# NVIDIA 驱动与 Optimus / PRIME offload。
#
# 广播-门控：被 modules/nixos/default.nix 无条件导入，只有 facts 里列出 nvidia 显卡的
# host 生效。驱动选择（videoDrivers）与 hardware.nvidia 参数都按同一个硬件事实门控：
# 把 videoDrivers 放在 desktop（gui 标签）里会让没有 NVIDIA 显卡的 gui host 也拉进
# nvidia 驱动程序，而 gui 标签描述的是"有没有图形会话"，不是"装了什么显卡"。
#
# facts.gpu.prime 是可选事实：只有 Optimus 双显卡机器才写它。单卡 NVIDIA host 不写
# prime 时仍然启用驱动，只是不开启 offload。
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
      hardware.nvidia.prime = {
        offload.enable = true;
        inherit (prime) intelBusId nvidiaBusId;
      };
    })
  ]);
}
