# 键盘重映射（NixOS）：Caps Lock 轻点 Escape，按住 Control。
{...}: {
  services.keyd = {
    enable = true;

    keyboards.default = {
      ids = ["*"];
      settings = {
        main = {
          capslock = "overload(control, esc)";
        };
      };
    };
  };
}
