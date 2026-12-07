# 图层定义与 Darwin 侧共用 units/kanata/layers.kbd；defcfg（linux-dev、
# continue-if-no-devs-found）由 services.kanata 生成，构建时会用 `kanata --check`
# 校验生成的配置。
{...}: {
  config = {
    services.kanata = {
      enable = true;

      keyboards.zine.config = builtins.readFile ./layers.kbd;
    };
  };
}
