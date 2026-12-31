#!/usr/bin/env python3
"""Validate SOPS encrypted files under ``secrets/*.yaml`` against ``.sops.yaml``.

Checks:
  1. Every ``secrets/*.yaml`` (excluding ``*.template``) has a top-level ``sops``
     metadata mapping.
  2. Every non-metadata leaf value is encrypted (matches ``ENC[...]``), catching
     accidental plaintext overwrites or empty secret files.
  3. Each file matches a rule in ``.sops.yaml`` and its ``sops.age[].recipient``
     set matches the rule's expected age recipients (catching recipient drift).

Exit codes: 0 = ok, 1 = one or more errors.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path
from typing import Any

import yaml

ENC_RE = re.compile(r"^ENC\[[A-Z0-9_]+,.*\]$", re.DOTALL)


def extract_expected_age_recipients(rule: dict[str, Any]) -> set[str]:
    recipients: set[str] = set()
    key_groups = rule.get("key_groups")
    if isinstance(key_groups, list):
        for group in key_groups:
            if not isinstance(group, dict):
                continue
            age = group.get("age")
            if isinstance(age, list):
                for entry in age:
                    if isinstance(entry, str):
                        recipients.add(entry.strip())
    elif isinstance(rule.get("age"), str):
        for item in rule["age"].split(","):
            item = item.strip()
            if item:
                recipients.add(item)
    return recipients


def find_matching_rule(
    rules: list[dict[str, Any]], rel_path: str
) -> dict[str, Any] | None:
    for rule in rules:
        pattern = rule.get("path_regex")
        if pattern and re.search(pattern, rel_path):
            return rule
    return None


def find_unencrypted_leaves(node: Any, path: str) -> list[str]:
    errors: list[str] = []
    if isinstance(node, dict):
        if not node:
            errors.append(f"{path}: empty mapping (expected encrypted values)")
        else:
            for key, value in node.items():
                child_path = f"{path}.{key}" if path else str(key)
                errors.extend(find_unencrypted_leaves(value, child_path))
    elif isinstance(node, list):
        if not node:
            errors.append(f"{path}: empty list (expected encrypted values)")
        else:
            for idx, item in enumerate(node):
                errors.extend(find_unencrypted_leaves(item, f"{path}[{idx}]"))
    elif isinstance(node, str):
        if not ENC_RE.match(node):
            errors.append(f"{path}: plaintext/unencrypted string value")
    else:
        errors.append(f"{path}: unencrypted {type(node).__name__} value")
    return errors


def check_repo(root: Path) -> list[str]:
    errors: list[str] = []
    sops_yaml = root / ".sops.yaml"
    secrets_dir = root / "secrets"

    if not sops_yaml.is_file():
        return [f"missing {sops_yaml}"]
    if not secrets_dir.is_dir():
        return [f"missing {secrets_dir}"]

    cfg = yaml.safe_load(sops_yaml.read_text(encoding="utf-8"))
    if not isinstance(cfg, dict) or not isinstance(cfg.get("creation_rules"), list):
        return [".sops.yaml: missing creation_rules list"]
    rules: list[dict[str, Any]] = cfg["creation_rules"]

    files = sorted(
        p
        for p in secrets_dir.glob("*.yaml")
        if p.is_file() and not p.name.endswith(".template")
    )
    if not files:
        return ["secrets/: no *.yaml files found"]

    for path in files:
        rel = path.relative_to(root).as_posix()
        try:
            doc = yaml.safe_load(path.read_text(encoding="utf-8"))
        except yaml.YAMLError as exc:
            errors.append(f"{rel}: invalid YAML: {exc}")
            continue

        if not isinstance(doc, dict) or not isinstance(doc.get("sops"), dict):
            errors.append(f"{rel}: missing top-level 'sops' metadata mapping")
            continue

        body = {k: v for k, v in doc.items() if k != "sops"}
        if not body:
            errors.append(f"{rel}: file has no secret keys (only sops metadata)")
        else:
            for err in find_unencrypted_leaves(body, ""):
                errors.append(f"{rel}: {err.lstrip('.')}")

        rule = find_matching_rule(rules, rel)
        if rule is None:
            errors.append(f"{rel}: no matching creation_rules entry in .sops.yaml")
            continue

        expected = extract_expected_age_recipients(rule)
        age_entries = doc["sops"].get("age") or []
        if not isinstance(age_entries, list):
            errors.append(f"{rel}: sops.age must be a list")
            continue
        actual = {
            entry["recipient"].strip()
            for entry in age_entries
            if isinstance(entry, dict) and isinstance(entry.get("recipient"), str)
        }

        non_pq = sorted(r for r in (expected | actual) if not r.startswith("age1pq1"))
        if non_pq:
            errors.append(
                f"{rel}: non post-quantum age recipient(s) found ({[r[:20] + '...' for r in non_pq]}); expected age1pq1..."
            )

        missing = sorted(expected - actual)
        extra = sorted(actual - expected)
        if missing or extra:
            parts = []
            if missing:
                parts.append(f"missing={missing}")
            if extra:
                parts.append(f"extra={extra}")
            errors.append(
                f"{rel}: age recipient drift ({', '.join(parts)}); run 'just sops-updatekeys'"
            )

    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path("."))
    args = parser.parse_args()

    errors = check_repo(args.root)
    if errors:
        for err in errors:
            print(f"error: {err}", file=sys.stderr)
        return 1

    count = len(
        [
            p
            for p in (args.root / "secrets").glob("*.yaml")
            if p.is_file() and not p.name.endswith(".template")
        ]
    )
    print(f"sops lint ok ({count} files checked)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
