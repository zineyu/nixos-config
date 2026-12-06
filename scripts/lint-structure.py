#!/usr/bin/env python3
"""结构 lint：把差异表达的约定变成 CI 门禁。

与 alejandra / deadnix / statix 的分工：那三个管语法与死代码，这个管**结构**——
每条规则对应的都是"差异被写到了错误的轴上"的具体失误。

  R1  模块不得按主机名分支（host.name / hostname ==），一律走 host.hasTag /
      host.platform / host.form / host.profile / host.facts。
  R2  imports 不得引用 host metadata：门控写在模块体内，imports 保持无条件，
      这样每台主机都会求值每个模块，轴谓词的拼写错误在四台机上同时暴露。
      通过 let 变量间接引用也算——解析 let 绑定后再判断，不再只搜字面量。
  R3  Machine File（hosts/*/home.nix）只允许 zine.* 赋值。上游 option 路径与
      home.packages 是漂移的发源地：机器差异必须落在有类型、有默认值的 knob 上。
  R4  每个非 readOnly 的 mkOption 必须声明 default —— knob 必须有默认值，
      否则设备文件就成了唯一取值处，差异表达退化。
  R5  标签是机器与模块之间的接口，两个方向都不许静默失效：模块读的标签必须有
      host 拥有（否则是拼写错误，或为不存在的机器写了门），host 的标签必须有
      模块读取（否则是拼写错误，或标签已无用途）。hasTag 的参数必须是字面量，
      否则这条规则看不见它。

实现用 tree-sitter 的 Nix 语法树，不按行做字符串匹配：`imports` 绑定、`let`
绑定、`mkOption` 调用、`binary_expression` 运算符都是语法节点，注释与字符串里的同形
文本不会被误判。

R2 的豁免写在 `imports` 那一行或它正上方：
`# lint-allow-imports-gate: <理由>`。只有这一处绑定被豁免，文件其余部分照常检查。

R5 只在 `inventory.nix` 在场时生效（它不在的目录树被当作片段，例如规则自测的
样例）；在场时两侧都必须能静态解析出字符串字面量。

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
    for path in nix_files(root, "modules", "programs"):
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
                    "模块按主机名分支；差异应写成 host.hasTag \"<tag>\"（描述）、host.{platform,form,profile}（轴）或 zine.* knob（程度）",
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
                        "模块按主机名分支；差异应写成 host.hasTag \"<tag>\"、host.{platform,form,profile} 或 zine.* knob",
                    )


def check_imports_are_unconditional(root: Path) -> None:
    """R2：imports 列表不得引用 host metadata（含经 let 变量的间接引用）。"""
    for path in nix_files(root, "modules", "programs"):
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


def check_machine_files(root: Path) -> None:
    """R3：hosts/*/home.nix 只允许 zine.* 赋值。"""
    for path in sorted((root / "hosts").glob("*/home.nix")):
        file = parse_file(path)
        body = file.module_body()
        if body is None:
            fail(path, 1, "R3", "无法定位 Machine File 的模块体；文件应是一个返回 attrset 的模块")
            continue
        for name, binding in file.bindings(body).items():
            if name != "zine" and not name.startswith("zine."):
                fail(
                    path,
                    file.line(binding),
                    "R3",
                    f"Machine File 写了 `{name}`；只允许 zine.* knob（软件归属看 host 的标签，参数走 knob）",
                )


def check_tag_coverage(root: Path) -> None:
    """R5：模块读的标签与 host 声明的标签必须两侧都有人。"""
    inventory = root / "inventory.nix"
    if not inventory.is_file():
        return

    declared: dict[str, list[tuple[str, int]]] = {}
    file = parse_file(inventory)
    body = file.module_body()
    if body is None:
        fail(inventory, 1, "R5", "无法定位 inventory.nix 的顶层 attrset")
        return
    for hostname, binding in file.bindings(body).items():
        entry = binding.child_by_field_name("expression")
        if entry is None or entry.type != "attrset_expression":
            continue
        tags_binding = file.bindings(entry).get("tags")
        if tags_binding is None:
            continue
        tags = tags_binding.child_by_field_name("expression")
        if tags is None or tags.type != "list_expression":
            fail(inventory, file.line(tags_binding), "R5", "tags 不是字面量列表，无法校验标签")
            continue
        for element in tags.named_children:
            if element.type != "string_expression":
                fail(inventory, file.line(element), "R5", "tags 里有非字面量元素，无法校验标签")
                continue
            declared.setdefault(file.text(element)[1:-1], []).append(
                (hostname, file.line(element))
            )

    read: dict[str, list[tuple[str, int]]] = {}
    for path in nix_files(root, "modules", "programs"):
        source = parse_file(path)
        for call in source.nodes("apply_expression"):
            function = call.child_by_field_name("function")
            if function is None or function.type != "select_expression":
                continue
            base = function.child_by_field_name("expression")
            if base is None or base.type != "variable_expression":
                continue
            if source.text(base.child_by_field_name("name")) != "host":
                continue
            if source.text(function.child_by_field_name("attrpath")).split(".")[-1] != "hasTag":
                continue
            argument = call.child_by_field_name("argument")
            if argument is None or argument.type != "string_expression":
                fail(
                    path,
                    source.line(call),
                    "R5",
                    "hasTag 的参数不是字符串字面量，标签覆盖检查看不见它；直接写标签名",
                )
                continue
            read.setdefault(source.text(argument)[1:-1], []).append(
                (str(path.relative_to(root)), source.line(call))
            )

    for tag, users in sorted(read.items()):
        if tag in declared:
            continue
        for user, line in users:
            fail(
                root / user,
                line,
                "R5",
                f'标签 "{tag}" 不属于任何 host；拼写错误，或这个门控的机器还不存在',
            )
    for tag, owners in sorted(declared.items()):
        if tag in read:
            continue
        line = owners[0][1]
        names = ", ".join(name for name, _ in owners)
        fail(
            inventory,
            line,
            "R5",
            f'标签 "{tag}"（{names}）没有任何模块读取；拼写错误，或这个标签已无用途',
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
    for path in nix_files(root, "modules", "programs"):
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
    check_tag_coverage(ROOT)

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
