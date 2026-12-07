# 主机三条正交轴（platform / form / profile）的词表。
#
# 每条轴都投影成“值的字符串 + 一组恒存在的布尔”，模块写 host.form.pc /
# host.profile.work，不写字符串比较：布尔对全词表恒存在，拼错是求值期错误
# 而不是静默 false。platform.linux 是便利谓词（nixos 或 wsl）。
#
# buildSystem 把 platform 映射到构建路径，flake.nix 读它选构造器。
let
  axes = {
    platform = [
      "nixos"
      "wsl"
      "darwin"
    ];
    form = [
      "vm"
      "pc"
      "server"
    ];
    profile = [
      "work"
      "personal"
    ];
  };

  # 新增 platform 时必须在这里表态：漏掉会在 flake 求值期报 attribute missing。
  buildSystem = {
    nixos = "nixos";
    wsl = "nixos";
    darwin = "darwin";
  };

  project = axis: values: value:
    if !(builtins.elem value values)
    then throw "host.${axis} = \"${value}\" 不在词表 ${builtins.toJSON values} 内"
    else
      {
        name = value;
      }
      // builtins.listToAttrs (
        builtins.map (candidate: {
          name = candidate;
          value = candidate == value;
        })
        values
      );
in {
  inherit axes buildSystem;

  platform = value:
    (project "platform" axes.platform value)
    // {
      # NixOS 用户空间（含 WSL）。需要“这是不是 NixOS”时读它。
      linux = builtins.elem value ["nixos" "wsl"];
    };

  form = value: project "form" axes.form value;

  profile = value: project "profile" axes.profile value;
}
