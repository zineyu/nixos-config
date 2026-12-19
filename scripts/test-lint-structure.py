#!/usr/bin/env python3
"""scripts/lint-structure.py 的自测：每条规则一正一反。

样例写成字符串再落盘，不在仓库里留 `.nix` 文件——否则 alejandra / deadnix /
statix 会把故意写坏的样例也当成仓库代码检查。

用法：python3 scripts/test-lint-structure.py
"""

from __future__ import annotations

import re
import subprocess
import sys
import tempfile
from pathlib import Path

SCRIPT = Path(__file__).resolve().with_name("lint-structure.py")

MODULE_SIMPLE = """\
{...}: {
  config = {
    example.enable = true;
  };
}
"""

CASES = [
    {
        "name": "ok：门控在模块体、knob 有默认值",
        "files": {
            "units/example/user.nix": """\
{
  host,
  lib,
  ...
}: let
  linux = host.platform.linux;
in {
  imports = [./leaf.nix];

  config = lib.mkIf linux {
    example.enable = true;
  };

  options.zine.example.size = lib.mkOption {
    type = lib.types.int;
    default = 12;
  };
}
"""
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R1：host.name 分支",
        "files": {
            "units/example/user.nix": """\
{host, ...}: {
  config = {
    example.name = host.name;
  };
}
"""
        },
        "exit": 1,
        "rules": {"R1"},
    },
    {
        "name": "R1：hostname 比较",
        "files": {
            "units/example/user.nix": """\
{hostname, ...}: {
  config = {
    example.enable = hostname == "desktop";
  };
}
"""
        },
        "exit": 1,
        "rules": {"R1"},
    },
    {
        "name": "R2：imports 直接引用 host",
        "files": {
            "units/example/user.nix": """\
{host, lib, ...}: {
  imports = lib.optionals (host.platform.linux) [./leaf.nix];
}
"""
        },
        "exit": 1,
        "rules": {"R2"},
    },
    {
        "name": "R2：经 let 变量间接引用 host",
        "files": {
            "units/example/user.nix": """\
{host, lib, ...}: let
  linux = host.platform.linux;
in {
  imports = lib.optionals linux [./leaf.nix];
}
"""
        },
        "exit": 1,
        "rules": {"R2"},
    },
    {
        "name": "R2：紧邻 imports 的豁免生效",
        "files": {
            "units/example/user.nix": """\
{host, lib, ...}: {
  # lint-allow-imports-gate: 第三方模块的 option 无法在模块体内关闭。
  imports = lib.optionals (host.platform.linux) [./leaf.nix];
}
"""
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R2：隔行的豁免不再生效",
        "files": {
            "units/example/user.nix": """\
{host, lib, ...}:
# lint-allow-imports-gate: 这条注释离 imports 太远。
{
  imports = lib.optionals (host.platform.linux) [./leaf.nix];
}
"""
        },
        "exit": 1,
        "rules": {"R2"},
    },
    {
        "name": "R3：Machine File 写了上游 option",
        "files": {
            "hosts/example/knobs.nix": """\
{...}: {
  zine.example.size = 14;
  programs.git.enable = true;
}
"""
        },
        "exit": 1,
        "rules": {"R3"},
    },
    {
        "name": "R3：只写 zine.* 通过",
        "files": {
            "hosts/example/knobs.nix": """\
{...}: {
  zine.example.size = 14;
}
"""
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R3：system.nix 写软件选择",
        "files": {
            "hosts/example/system.nix": """\
{pkgs, ...}: {
  boot.kernelPackages = pkgs.linuxPackages_latest;
  programs.git.enable = true;
}
"""
        },
        "exit": 1,
        "rules": {"R3"},
    },
    {
        "name": "R3：system.nix 开启服务",
        "files": {
            "hosts/example/system.nix": """\
{...}: {
  services.keyd = {
    enable = true;
    keyboards.default.ids = ["*"];
  };
}
"""
        },
        "exit": 1,
        "rules": {"R3"},
    },
    {
        "name": "R3：system.nix 只写机器事实",
        "files": {
            "hosts/example/system.nix": """\
{pkgs, ...}: {
  boot.kernelPackages = pkgs.linuxPackages_latest;
  sops.age.keyFile = "/var/lib/sops-nix/key.txt";
  services.logrotate.checkConfig = false;
  networking.domain = "";
  system.stateVersion = "26.05";
  zine.services.sshd.vpnOnly = false;
}
"""
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R4：knob 没有 default",
        "files": {
            "units/example/user.nix": """\
{lib, ...}: {
  options.zine.example.size = lib.mkOption {
    type = lib.types.int;
  };
}
"""
        },
        "exit": 1,
        "rules": {"R4"},
    },
    {
        "name": "R4：只读投影与其中的子选项不需要 default",
        "files": {
            "units/example/user.nix": """\
{lib, ...}: {
  options.zine.example = lib.mkOption {
    readOnly = true;
    type = lib.types.submodule {
      options.size = lib.mkOption {
        type = lib.types.int;
      };
    };
  };
}
"""
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R4：只有 defaultText 也算有默认值",
        "files": {
            "units/example/user.nix": """\
{lib, ...}: {
  options.zine.example.size = lib.mkOption {
    type = lib.types.int;
    defaultText = lib.literalExpression "12";
  };
}
"""
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R5：机器列出的 unit 与目录两侧都有人",
        "files": {
            "units/example/user.nix": MODULE_SIMPLE,
            "hosts/example/units.nix": '[\n  "example"\n]\n',
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R5：机器列出的 unit 拼错",
        "files": {
            "units/example/user.nix": MODULE_SIMPLE,
            "hosts/example/units.nix": '[\n  "exmaple"\n]\n',
        },
        "exit": 1,
        "rules": {"R5"},
    },
    {
        "name": "R5：unit 没有被任何机器列出",
        "files": {
            "units/example/user.nix": MODULE_SIMPLE,
            "hosts/example/units.nix": "[\n]\n",
        },
        "exit": 1,
        "rules": {"R5"},
    },
    {
        "name": "R5：子系统没有被任何机器列出",
        "files": {
            "units/example/user.nix": MODULE_SIMPLE,
            "env/demo/system/default.nix": MODULE_SIMPLE,
            "hosts/example/units.nix": '[\n  "example"\n]\n',
        },
        "exit": 1,
        "rules": {"R5"},
    },
    {
        "name": "R3：hardware.nix 开启服务被拦",
        "files": {
            "hosts/example/hardware.nix": """\
{...}: {
  fileSystems."/".device = "/dev/vda1";
  services.asusd.enable = true;
}
"""
        },
        "exit": 1,
        "rules": {"R3"},
    },
    {
        "name": "R5：有 inventory.nix 时捕获单层死文件",
        "files": {
            "inventory.nix": """\
{
  mac = {
    platform = "darwin";
    userEnvironment = true;
  };
}
""",
            "units/kanata/darwin.nix": MODULE_SIMPLE,
            "units/kanata/system.nix": MODULE_SIMPLE,
            "hosts/mac/units.nix": '[\n  "kanata"\n]\n',
        },
        "exit": 1,
        "rules": {"R5"},
    },
    {
        "name": "R5：有 inventory.nix 时捕获与主机层无交集的 unit",
        "files": {
            "inventory.nix": """\
{
  srv = {
    platform = "nixos";
  };
}
""",
            "units/cli/user.nix": MODULE_SIMPLE,
            "hosts/srv/units.nix": '[\n  "cli"\n]\n',
        },
        "exit": 1,
        "rules": {"R5"},
    },
    {
        "name": "R5：有 inventory.nix 时各层均被消费则通过",
        "files": {
            "inventory.nix": """\
{
  mac = {
    platform = "darwin";
    userEnvironment = true;
  };
  box = {
    platform = "nixos";
    userEnvironment = true;
  };
}
""",
            "units/demo/darwin.nix": MODULE_SIMPLE,
            "units/demo/system.nix": MODULE_SIMPLE,
            "units/demo/user.nix": MODULE_SIMPLE,
            "hosts/mac/units.nix": '[\n  "demo"\n]\n',
            "hosts/box/units.nix": '[\n  "demo"\n]\n',
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R5：没有 units/ 的片段树不校验覆盖",
        "files": {
            "env/demo/system/default.nix": MODULE_SIMPLE,
        },
        "exit": 0,
        "rules": set(),
    },
]


def main() -> int:
    failures: list[str] = []
    for case in CASES:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for relative, content in case["files"].items():
                target = root / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(content, encoding="utf-8")
            process = subprocess.run(
                [sys.executable, str(SCRIPT), "--root", str(root), "--quiet"],
                capture_output=True,
                text=True,
            )

        rules = set(re.findall(r"\[(R\d)\]", process.stdout))
        problems = []
        if process.returncode != case["exit"]:
            problems.append(f"exit={process.returncode}，期望 {case['exit']}")
        if rules != case["rules"]:
            problems.append(f"规则 {sorted(rules)}，期望 {sorted(case['rules'])}")
        # 脚本自身失败（例如未设 NIX_TREE_SITTER_NIX）也以退出码 1 结束，
        # 这时 stderr 才是真正原因；只报 "exit=1，期望 0" 会退化成猜谜。
        if problems and process.stderr.strip():
            problems.append(f"stderr：{process.stderr.strip()}")
        if problems:
            failures.append(f"{case['name']}：；".join(problems))
            if process.stdout.strip():
                failures.append(process.stdout.strip())

    if failures:
        print("lint-structure 自测失败：\n")
        for failure in failures:
            print(f"  {failure}\n")
        return 1

    print(f"lint-structure 自测通过：{len(CASES)} 个样例。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
