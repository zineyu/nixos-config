#!/usr/bin/env python3
"""结构 lint：把差异表达的约定变成 CI 门禁。

与 alejandra / deadnix / statix 的分工：那三个管语法与死代码，这个管**结构**——
每条规则对应的都是"差异被写到了错误的轴上"的具体失误。

  R1  模块不得按主机名分支（host.name / hostname ==），一律走
      host.platform / host.facts。
  R2  imports 不得引用 host metadata：门控写在模块体内，imports 保持无条件，
      这样每台主机都会求值每个模块，轴谓词的拼写错误在四台机上同时暴露。
      通过 let 变量间接引用也算——解析 let 绑定后再判断，不再只搜字面量。
  R3  hosts/*/knobs.nix 只允许 zine.* 赋值；hosts/*/system.nix 只允许机器事实
      （boot、sops、networking、users、system、time、fonts、nix-homebrew、homebrew、
      zramSwap、hardware、services）与 zine.* option，且 services.*.enable 不得写在
      主机文件里。上游 option 路径与 home.packages 是漂移的发源地：机器差异必须落在
      有类型、有默认值的 knob 上，软件归属写在 hosts/<hostname>/units.nix。
  R4  每个非 readOnly 的 mkOption 必须声明 default —— knob 必须有默认值，
      否则设备文件就成了唯一取值处，差异表达退化。
  R5  unit 与子系统是机器与模块之间的接口，两个方向都不许静默失效：
      hosts/*/units.nix 与 hosts/*/envs.nix 里的每个名字都必须存在（否则是拼写
      错误），每个带模块文件的 units/*/ 与每个 env/<name>/{system,home,darwin}/
      都必须被至少一台机器列出（否则是孤儿）。名字必须是字面量字符串，否则这条
      规则看不见它。

实现用 tree-sitter 的 Nix 语法树，不按行做字符串匹配：`imports` 绑定、`let`
绑定、`mkOption` 调用、`binary_expression` 运算符都是语法节点，注释与字符串里的同形
文本不会被误判。

R2 的豁免写在 `imports` 那一行或它正上方：
`# lint-allow-imports-gate: <理由>`。只有这一处绑定被豁免，文件其余部分照常检查。

R5 只在 `units/` 与 `hosts/` 都在场时生效（都不在的目录树被当作片段，例如
规则自测的样例）；在场时两侧都必须能静态解析出字符串字面量。

语法树由环境变量 NIX_TREE_SITTER_NIX 指向的 grammar 提供（devenv 与
checks.x86_64-linux.lint 都会注入）。规则的自测在 scripts/test-lint-structure.py。

用法：python3 scripts/lint-structure.py [--quiet] [--root PATH]
"""

from __future__ import annotations

import argparse
import ctypes
import os
import sys
import warnings
from pathlib import Path

warnings.filterwarnings("ignore", category=DeprecationWarning)

GRAMMAR_ENV = "NIX_TREE_SITTER_NIX"
MARKER = "lint-allow-imports-gate"

ROOT: Path
PARSER = None
violations: list[str] = []


def fail(path: Path, line: int, rule: str, message: str) -> None:
    try:
        rel = path.relative_to(ROOT)
    except ValueError:
        rel = path
    violations.append(f"{rel}:{line}: [{rule}] {message}")


def load_parser():
    grammar = os.environ.get(GRAMMAR_ENV)
    if not grammar:
        sys.exit(
            f"{GRAMMAR_ENV} 未设置，无法读 Nix 语法树。\n"
            "在仓库根目录执行 `devenv shell` 后再运行；"
            "CI 由 checks.x86_64-linux.lint 注入该变量。"
        )

    from tree_sitter import Language, Parser

    lib = ctypes.CDLL(grammar)
    lib.tree_sitter_nix.restype = ctypes.c_void_p
    return Parser(Language(lib.tree_sitter_nix()))


class NixFile:
    def __init__(self, path: Path, root, source: bytes) -> None:
        self.path = path
        self.root = root
        self.source = source
        self._lines = source.decode("utf-8", "replace").splitlines()

    def text(self, node) -> str:
        return self.source[node.start_byte : node.end_byte].decode("utf-8", "replace")

    def line(self, node) -> int:
        return node.start_point.row + 1

    def nodes(self, *types: str):
        stack = [self.root]
        while stack:
            node = stack.pop()
            if node.type in types:
                yield node
            stack.extend(reversed(node.named_children))

    def module_body(self):
        expr = self.root
        if expr.type == "source_code":
            expr = expr.child_by_field_name("expression")
        while expr is not None:
            if expr.type == "parenthesized_expression":
                expr = expr.named_children[0] if expr.named_children else None
            elif expr.type in ("function_expression", "let_expression"):
                expr = expr.child_by_field_name("body")
            elif expr.type == "attrset_expression":
                return expr
            else:
                return None
        return None

    def bindings(self, attrset) -> dict[str, object]:
        """attrset 的直接绑定：attrpath 文本 → binding 节点。"""
        binding_set = next(
            (child for child in attrset.named_children if child.type == "binding_set"),
            None,
        )
        if binding_set is None:
            return {}
        return {
            self.text(child.child_by_field_name("attrpath")): child
            for child in binding_set.named_children
            if child.type == "binding"
        }

    def let_scope(self) -> dict[str, object]:
        """模块体外层 let 链的绑定：变量名 → 值节点。"""
        scope: dict[str, object] = {}
        expr = self.root
        if expr.type == "source_code":
            expr = expr.child_by_field_name("expression")
        while expr is not None:
            if expr.type == "parenthesized_expression":
                expr = expr.named_children[0] if expr.named_children else None
            elif expr.type == "function_expression":
                expr = expr.child_by_field_name("body")
            elif expr.type == "let_expression":
                binding_set = next(
                    (child for child in expr.named_children if child.type == "binding_set"),
                    None,
                )
                if binding_set is not None:
                    for binding in binding_set.named_children:
                        if binding.type != "binding":
                            continue
                        name = self.text(binding.child_by_field_name("attrpath"))
                        scope[name] = binding.child_by_field_name("expression")
                expr = expr.child_by_field_name("body")
            else:
                return scope
        return scope

    def host_refs(self, node, scope: dict[str, object], seen: frozenset[str] = frozenset()):
        """node 里对 host metadata 的引用；let 绑定递归展开。"""
        refs = []
        stack = [node]
        while stack:
            current = stack.pop()
            if current.type == "variable_expression":
                name = self.text(current.child_by_field_name("name"))
                if name == "host":
                    refs.append(current)
                    continue
                if name in scope and name not in seen:
                    refs.extend(self.host_refs(scope[name], scope, seen | {name}))
                    continue
            stack.extend(reversed(current.named_children))
        return refs

    def gate_allowed(self, binding) -> bool:
        """imports 绑定自身或它正上方的连续注释块里出现豁免标记。"""
        row = binding.start_point.row
        if 0 <= row < len(self._lines) and MARKER in self._lines[row]:
            return True
        candidate = row - 1
        while candidate >= 0:
            line = self._lines[candidate].strip()
            if not line.startswith("#"):
                return False
            if MARKER in line:
                return True
            candidate -= 1
        return False


def parse_file(path: Path) -> NixFile:
    source = path.read_bytes()
    tree = PARSER.parse(source)
    return NixFile(path, tree.root_node, source)


def nix_files(root: Path, *trees: str) -> list[Path]:
    files: list[Path] = []
    for tree in trees:
        files.extend(sorted((root / tree).rglob("*.nix")))
    return [path for path in files if ".devenv" not in path.parts]


def check_hostname_branches(root: Path) -> None:
    """R1：模块里不得出现按主机名分支。"""
    for path in nix_files(root, "env", "units"):
        file = parse_file(path)
        for select in file.nodes("select_expression"):
            base = select.child_by_field_name("expression")
            if base.type != "variable_expression":
                continue
            if file.text(base.child_by_field_name("name")) != "host":
                continue
            attrpath = file.text(select.child_by_field_name("attrpath"))
            if attrpath.split(".")[0] == "name":
                fail(
                    path,
                    file.line(select),
                    "R1",
                    "模块按主机名分支；差异应写成 host.platform（平台）、host.facts（硬件事实）或 zine.* option（程度）",
                )
        for binary in file.nodes("binary_expression"):
            operator = file.text(binary.child_by_field_name("operator"))
            if operator not in ("==", "!="):
                continue
            for side in ("left", "right"):
                operand = binary.child_by_field_name(side)
                if operand is None or operand.type != "variable_expression":
                    continue
                if file.text(operand.child_by_field_name("name")) == "hostname":
                    fail(
                        path,
                        file.line(binary),
                        "R1",
                        "模块按主机名分支；差异应写成 host.platform、host.facts 或 zine.* option",
                    )


def check_imports_are_unconditional(root: Path) -> None:
    """R2：imports 列表不得引用 host metadata（含经 let 变量的间接引用）。"""
    for path in nix_files(root, "env", "units"):
        file = parse_file(path)
        scope = file.let_scope()
        for binding in file.nodes("binding"):
            attrpath = binding.child_by_field_name("attrpath")
            if file.text(attrpath) != "imports":
                continue
            value = binding.child_by_field_name("expression")
            refs = file.host_refs(value, scope)
            if refs and not file.gate_allowed(binding):
                direct = bool(file.host_refs(value, {}))
                via = "" if direct else "（经 let 变量间接引用）"
                fail(
                    path,
                    file.line(binding),
                    "R2",
                    f"imports 引用了 host metadata{via}；把门控移进模块体（config = lib.mkIf …），"
                    f"整棵树的第三方模块门控需在 imports 上方写 `# {MARKER}: <理由>`",
                )


SYSTEM_FACT_ROOTS = {
    "boot",
    "sops",
    "networking",
    "users",
    "system",
    "time",
    "fonts",
    "nix-homebrew",
    "homebrew",
    "zramSwap",
    "hardware",
    "services",
    "zine",
}


def flatten_bindings(file: NixFile, attrset, prefix: str = "") -> list[tuple[str, object]]:
    """把 attrset 内的嵌套绑定展开成完整 attrpath → binding 节点。"""
    result: list[tuple[str, object]] = []
    for name, binding in file.bindings(attrset).items():
        path = f"{prefix}.{name}" if prefix else name
        value = binding.child_by_field_name("expression")
        if value is not None and value.type == "attrset_expression":
            nested = flatten_bindings(file, value, path)
            if nested:
                result.extend(nested)
                continue
        result.append((path, binding))
    return result


def check_machine_files(root: Path) -> None:
    """R3：knobs.nix 只允许 zine.*；system.nix 只允许机器事实与 zine.*。"""
    for path in sorted((root / "hosts").glob("*/knobs.nix")):
        file = parse_file(path)
        body = file.module_body()
        if body is None:
            fail(path, 1, "R3", "无法定位 knobs.nix 的模块体；文件应是一个返回 attrset 的模块")
            continue
        for name, binding in file.bindings(body).items():
            if name != "zine" and not name.startswith("zine."):
                fail(
                    path,
                    file.line(binding),
                    "R3",
                    f"knobs.nix 写了 `{name}`；只允许 zine.* option（软件归属写在 hosts/<hostname>/units.nix，参数走 zine.* option）",
                )

    allowed = "、".join(sorted(SYSTEM_FACT_ROOTS))
    for path in sorted((root / "hosts").glob("*/system.nix")):
        file = parse_file(path)
        body = file.module_body()
        if body is None:
            fail(path, 1, "R3", "无法定位 system.nix 的模块体；文件应是一个返回 attrset 的模块")
            continue
        for name, binding in flatten_bindings(file, body):
            root_name = name.split(".", 1)[0]
            if root_name not in SYSTEM_FACT_ROOTS:
                fail(
                    path,
                    file.line(binding),
                    "R3",
                    f"system.nix 写了 `{name}`；只允许机器事实（{allowed}）与 zine.* option，软件归属写在 hosts/<hostname>/units.nix",
                )
            elif root_name == "services" and name.endswith(".enable"):
                fail(
                    path,
                    file.line(binding),
                    "R3",
                    f"system.nix 写了 `{name}`；服务开关属于 unit，写在 hosts/<hostname>/units.nix",
                )

    for path in sorted((root / "hosts").glob("*/hardware.nix")):
        file = parse_file(path)
        body = file.module_body()
        if body is None:
            continue
        for name, binding in flatten_bindings(file, body):
            root_name = name.split(".", 1)[0]
            if (root_name == "services" and name.endswith(".enable")) or root_name == "systemd":
                fail(
                    path,
                    file.line(binding),
                    "R3",
                    f"hardware.nix 写了 `{name}`；服务开关与 systemd 单元属于 unit 或子系统，不放在 hardware.nix",
                )


def top_level_list(file: NixFile):
    expr = file.root
    if expr.type == "source_code":
        expr = expr.child_by_field_name("expression")
    while expr is not None and expr.type == "parenthesized_expression":
        expr = expr.named_children[0] if expr.named_children else None
    if expr is not None and expr.type == "list_expression":
        return expr
    return None


def read_name_list(path: Path) -> list[tuple[str, int]]:
    """机器文件里的名称列表：字面量字符串 → (名字, 行号)。"""
    file = parse_file(path)
    node = top_level_list(file)
    if node is None:
        fail(path, 1, "R5", "无法定位名称列表；文件应是一个字符串列表")
        return []
    names: list[tuple[str, int]] = []
    for element in node.named_children:
        if element.type != "string_expression":
            fail(path, file.line(element), "R5", "名称不是字符串字面量，覆盖检查看不见它")
            continue
        names.append((file.text(element)[1:-1], file.line(element)))
    return names


def read_inventory_layers(root: Path) -> dict[str, set[str]] | None:
    """从 inventory.nix 静态读取每台主机消费的 unit 层文件集合。

    返回 hostname -> {"system.nix" | "darwin.nix", "user.nix"?}；
    inventory.nix 不在场时返回 None（例如精简自测片段）。
    """
    inv_path = root / "inventory.nix"
    if not inv_path.is_file():
        return None
    file = parse_file(inv_path)
    body = file.module_body()
    if body is None:
        return None

    host_layers: dict[str, set[str]] = {}
    for host_name, binding in file.bindings(body).items():
        val = binding.child_by_field_name("expression")
        if val is None or val.type != "attrset_expression":
            continue
        attrs = file.bindings(val)
        layers: set[str] = set()

        plat_binding = attrs.get("platform")
        if plat_binding is not None:
            plat_expr = plat_binding.child_by_field_name("expression")
            if plat_expr is not None and plat_expr.type == "string_expression":
                plat = file.text(plat_expr)[1:-1]
                if plat in ("nixos", "wsl"):
                    layers.add("system.nix")
                elif plat == "darwin":
                    layers.add("darwin.nix")

        ue_binding = attrs.get("userEnvironment")
        if ue_binding is not None:
            ue_expr = ue_binding.child_by_field_name("expression")
            if ue_expr is not None and file.text(ue_expr) == "true":
                layers.add("user.nix")

        host_layers[host_name] = layers
    return host_layers


def check_unit_coverage(root: Path) -> None:
    """R5：机器列出的名字与 units/、env/ 两侧都必须有人（含按平台层的精确覆盖）。"""
    units_dir = root / "units"
    hosts_dir = root / "hosts"
    if not units_dir.is_dir() or not hosts_dir.is_dir():
        return

    layers = ("user.nix", "system.nix", "darwin.nix")
    host_layers = read_inventory_layers(root)

    def module_files(directory: Path) -> list[str]:
        return [layer for layer in layers if (directory / layer).is_file()]

    units = {p.name: p for p in units_dir.iterdir() if p.is_dir()}
    listed: dict[str, list[tuple[Path, int]]] = {}
    covered_layers: set[tuple[str, str]] = set()
    for path in sorted(hosts_dir.glob("*/units.nix")):
        host_name = path.parent.name
        active_layers = host_layers.get(host_name) if host_layers is not None else None
        for name, line in read_name_list(path):
            listed.setdefault(name, []).append((path, line))
            directory = units.get(name)
            if directory is None:
                fail(path, line, "R5", f'unit "{name}" 不存在（units/{name}/）')
                continue
            present = module_files(directory)
            if not present:
                fail(
                    path,
                    line,
                    "R5",
                    f'unit "{name}" 没有模块文件（{"、".join(layers)}）；只有 package.nix 的话不能列在这里',
                )
                continue
            if active_layers is not None:
                matched = [layer for layer in present if layer in active_layers]
                if not matched:
                    fail(
                        path,
                        line,
                        "R5",
                        f'unit "{name}" 仅有 {"、".join(present)}，与主机 "{host_name}" 的层（{"、".join(sorted(active_layers))}）无交集，列出不会生效',
                    )
                for layer in matched:
                    covered_layers.add((name, layer))

    for name, directory in sorted(units.items()):
        present = module_files(directory)
        if not present:
            continue
        if name not in listed:
            fail(
                directory,
                1,
                "R5",
                f'unit "{name}" 没有被任何主机的 units.nix 列出；没有列出的 unit 不会生效',
            )
        elif host_layers is not None:
            for layer in present:
                if (name, layer) not in covered_layers:
                    fail(
                        directory / layer,
                        1,
                        "R5",
                        f'units/{name}/{layer} 没有被任何消费该层的主机使用（死层文件）',
                    )

    env_dir = root / "env"
    if not env_dir.is_dir():
        return
    subsystems = {
        p.name: p
        for p in env_dir.iterdir()
        if p.is_dir()
        and p.name != "base"
        and any((p / layer / "default.nix").is_file() for layer in ("system", "home", "darwin"))
    }
    listed_envs: dict[str, list[tuple[Path, int]]] = {}
    for path in sorted(hosts_dir.glob("*/envs.nix")):
        for name, line in read_name_list(path):
            listed_envs.setdefault(name, []).append((path, line))
            if name not in subsystems:
                fail(
                    path,
                    line,
                    "R5",
                    f'子系统 "{name}" 不存在（env/{name}/{{system,home}}/default.nix）',
                )
    for name, directory in sorted(subsystems.items()):
        if name not in listed_envs:
            fail(
                directory,
                1,
                "R5",
                f'子系统 "{name}" 没有被任何主机的 envs.nix 列出；没有列出的子系统不会生效',
            )


def is_mkoption(file: NixFile, call) -> bool:
    function = call.child_by_field_name("function")
    if function is None:
        return False
    if function.type == "select_expression":
        last = file.text(function.child_by_field_name("attrpath")).split(".")[-1]
    elif function.type == "variable_expression":
        last = file.text(function.child_by_field_name("name"))
    else:
        return False
    return last == "mkOption"


def check_option_defaults(root: Path) -> None:
    """R4：非 readOnly 的 mkOption 必须有 default。"""
    for path in nix_files(root, "env", "units"):
        file = parse_file(path)
        options = []
        for call in file.nodes("apply_expression"):
            if not is_mkoption(file, call):
                continue
            argument = call.child_by_field_name("argument")
            if argument is None or argument.type != "attrset_expression":
                continue
            bindings = file.bindings(argument)
            read_only_value = (
                bindings["readOnly"].child_by_field_name("expression") if "readOnly" in bindings else None
            )
            read_only = read_only_value is not None and file.text(read_only_value) == "true"
            options.append((call, bindings, read_only))

        read_only_spans = [
            (call.start_byte, call.end_byte) for call, _, read_only in options if read_only
        ]
        for call, bindings, read_only in options:
            if read_only:
                continue
            # 只读投影里的子选项由 config 赋值，不需要 default。
            if any(start < call.start_byte and call.end_byte <= end for start, end in read_only_spans):
                continue
            if "default" not in bindings and "defaultText" not in bindings:
                fail(path, file.line(call), "R4", "mkOption 没有 default；knob 必须有默认值")


def main() -> int:
    parser = argparse.ArgumentParser(description="Nix 结构 lint（R1–R5，AST 版）")
    parser.add_argument("--root", default=None, help="仓库根目录（默认脚本的上一级）")
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args()

    global ROOT, PARSER
    ROOT = Path(args.root).resolve() if args.root else Path(__file__).resolve().parent.parent
    PARSER = load_parser()

    check_hostname_branches(ROOT)
    check_imports_are_unconditional(ROOT)
    check_machine_files(ROOT)
    check_option_defaults(ROOT)
    check_unit_coverage(ROOT)

    if violations:
        print("结构 lint 失败：\n")
        for violation in violations:
            print(f"  {violation}")
        print(f"\n共 {len(violations)} 处。规则说明见本脚本顶部的文档字符串")
        return 1

    if not args.quiet:
        print("结构 lint 通过：R1–R5 全部满足。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
