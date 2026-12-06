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

INVENTORY_WITH_GUI = """\
{
  example = {
    tags = [
      "gui"
    ];
  };
}
"""

MODULE_READING_GUI = """\
{
  host,
  lib,
  ...
}: {
  config = lib.mkIf (host.hasTag "gui") {
    example.enable = true;
  };
}
"""

CASES = [
    {
        "name": "ok：门控在模块体、knob 有默认值",
        "files": {
            "modules/example.nix": """\
{
  host,
  lib,
  ...
}: let
  gui = host.hasTag "gui";
in {
  imports = [./leaf.nix];

  config = lib.mkIf gui {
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
            "modules/example.nix": """\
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
            "modules/example.nix": """\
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
            "modules/example.nix": """\
{host, lib, ...}: {
  imports = lib.optionals (host.hasTag "gui") [./leaf.nix];
}
"""
        },
        "exit": 1,
        "rules": {"R2"},
    },
    {
        "name": "R2：经 let 变量间接引用 host",
        "files": {
            "modules/example.nix": """\
{host, lib, ...}: let
  gui = host.hasTag "gui";
in {
  imports = lib.optionals gui [./leaf.nix];
}
"""
        },
        "exit": 1,
        "rules": {"R2"},
    },
    {
        "name": "R2：紧邻 imports 的豁免生效",
        "files": {
            "modules/example.nix": """\
{host, lib, ...}: {
  # lint-allow-imports-gate: 第三方模块的 option 无法在模块体内关闭。
  imports = lib.optionals (host.hasTag "gui") [./leaf.nix];
}
"""
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R2：隔行的豁免不再生效",
        "files": {
            "modules/example.nix": """\
{host, lib, ...}:
# lint-allow-imports-gate: 这条注释离 imports 太远。
{
  imports = lib.optionals (host.hasTag "gui") [./leaf.nix];
}
"""
        },
        "exit": 1,
        "rules": {"R2"},
    },
    {
        "name": "R3：Machine File 写了上游 option",
        "files": {
            "hosts/example/home.nix": """\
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
            "hosts/example/home.nix": """\
{...}: {
  zine.example.size = 14;
}
"""
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R4：knob 没有 default",
        "files": {
            "modules/example.nix": """\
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
            "modules/example.nix": """\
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
            "modules/example.nix": """\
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
        "name": "R5：读的标签两侧都有人",
        "files": {
            "inventory.nix": INVENTORY_WITH_GUI,
            "modules/example.nix": MODULE_READING_GUI,
        },
        "exit": 0,
        "rules": set(),
    },
    {
        "name": "R5：模块读的标签拼错",
        "files": {
            "inventory.nix": INVENTORY_WITH_GUI,
            "modules/example.nix": MODULE_READING_GUI.replace("gui", "guy"),
        },
        "exit": 1,
        "rules": {"R5"},
    },
    {
        "name": "R5：host 的标签没有模块读取",
        "files": {
            "inventory.nix": INVENTORY_WITH_GUI.replace('"gui"', '"docker"'),
            "modules/example.nix": MODULE_READING_GUI,
        },
        "exit": 1,
        "rules": {"R5"},
    },
    {
        "name": "R5：hasTag 的参数不是字面量",
        "files": {
            "inventory.nix": INVENTORY_WITH_GUI,
            "modules/example.nix": """\
{host, lib, ...}: let
  tag = "gui";
in {
  config = lib.mkIf (host.hasTag tag) {
    example.enable = true;
  };
}
""",
        },
        "exit": 1,
        "rules": {"R5"},
    },
    {
        "name": "R5：没有 inventory.nix 的片段树不校验标签",
        "files": {
            "modules/example.nix": MODULE_READING_GUI,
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
