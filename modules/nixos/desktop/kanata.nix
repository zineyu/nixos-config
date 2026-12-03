# 键盘重映射：Caps Lock 轻点为 Escape、按住为 Ctrl。
#
# 图层定义与 Darwin 侧共用 modules/shared/kanata/layers.kbd；defcfg（linux-dev、
# continue-if-no-devs-found）由 services.kanata 生成，构建时会用 `kanata --check`
# 校验生成的配置。
{...}: {
  services.kanata = {
    enable = true;

    keyboards.zine.config = builtins.readFile ../../shared/kanata/layers.kbd;
  };
}
