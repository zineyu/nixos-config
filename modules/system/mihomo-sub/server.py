#!/usr/bin/env python3
"""Serve Mihomo subscriptions derived from config.yaml and sops-decrypted proxies."""

from __future__ import annotations

import argparse
import copy
import ipaddress
import sys
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

import yaml


class NoAliasSafeDumper(yaml.SafeDumper):
    """Prevent PyYAML from emitting &id001/*id001 anchors in generated subscriptions."""

    def ignore_aliases(self, data: object) -> bool:
        return True


def dump_yaml(data: object) -> bytes:
    return yaml.dump(
        data,
        Dumper=NoAliasSafeDumper,
        allow_unicode=True,
        sort_keys=False,
    ).encode("utf-8")


def build_payloads(template_path: Path, proxies_path: Path) -> dict[str, tuple[bytes, str]]:
    proxies_raw = proxies_path.read_bytes()
    proxies_doc = yaml.safe_load(proxies_raw)
    if not isinstance(proxies_doc, dict) or not isinstance(proxies_doc.get("proxies"), list):
        raise ValueError(f"{proxies_path} must be a YAML mapping with a 'proxies' list")
    proxies = proxies_doc["proxies"]

    base = yaml.safe_load(template_path.read_text(encoding="utf-8"))
    if not isinstance(base, dict):
        raise ValueError(f"{template_path} must be a YAML mapping")

    # 通用完整订阅（/sub）：内联节点、展开锚点、去除仅限本机 Linux 守护进程的选项。
    sub = copy.deepcopy(base)
    sub.pop("rule-anchor", None)
    sub.pop("proxy-providers", None)
    sub.pop("external-controller", None)
    sub["proxies"] = copy.deepcopy(proxies)

    for group in sub.get("proxy-groups", []):
        if not isinstance(group, dict):
            continue
        uses = group.get("use")
        if isinstance(uses, list) and "nodes" in uses:
            remaining = [name for name in uses if name != "nodes"]
            if remaining:
                group["use"] = remaining
            else:
                group.pop("use", None)
            group["include-all-proxies"] = True

    if isinstance(sub.get("tun"), dict):
        sub["tun"].pop("auto-redirect", None)

    # 移动端精简订阅（/sub/mobile）：移除由手机 App 自行接管的 TUN/监听与进程规则。
    mobile = copy.deepcopy(sub)
    for key in ("tun", "mixed-port", "profile", "external-controller"):
        mobile.pop(key, None)
    if isinstance(mobile.get("dns"), dict):
        mobile["dns"].pop("listen", None)
    if isinstance(mobile.get("rules"), list):
        mobile["rules"] = [
            rule
            for rule in mobile["rules"]
            if not (isinstance(rule, str) and rule.startswith("PROCESS-NAME,"))
        ]

    return {
        "/sub": (dump_yaml(sub), "mihomo.yaml"),
        "/sub/mobile": (dump_yaml(mobile), "mihomo-mobile.yaml"),
        "/proxies.yaml": (proxies_raw, "mihomo-proxies.yaml"),
    }


def make_handler(
    payloads: dict[str, tuple[bytes, str]],
    allowed_network: ipaddress.IPv4Network | ipaddress.IPv6Network,
) -> type[BaseHTTPRequestHandler]:
    class SubscriptionHandler(BaseHTTPRequestHandler):
        def _is_allowed(self) -> bool:
            addr = ipaddress.ip_address(self.client_address[0])
            if isinstance(addr, ipaddress.IPv6Address) and addr.ipv4_mapped is not None:
                addr = addr.ipv4_mapped
            return addr.is_loopback or (addr in allowed_network)

        def _serve(self, send_body: bool) -> None:
            if not self._is_allowed():
                self.send_error(HTTPStatus.FORBIDDEN, "Forbidden")
                return

            path = urlsplit(self.path).path
            if path == "/healthz":
                body = b"ok\n"
                self.send_response(HTTPStatus.OK)
                self.send_header("Content-Type", "text/plain; charset=utf-8")
                self.send_header("Content-Length", str(len(body)))
                self.send_header("Cache-Control", "no-store")
                self.end_headers()
                if send_body:
                    self.wfile.write(body)
                return

            entry = payloads.get(path)
            if entry is None:
                self.send_error(HTTPStatus.NOT_FOUND, "Not Found")
                return

            body, filename = entry
            self.send_response(HTTPStatus.OK)
            self.send_header("Content-Type", "text/yaml; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("profile-update-interval", "24")
            self.send_header("content-disposition", f'attachment; filename="{filename}"')
            self.end_headers()
            if send_body:
                self.wfile.write(body)

        def do_GET(self) -> None:  # noqa: N802
            self._serve(send_body=True)

        def do_HEAD(self) -> None:  # noqa: N802
            self._serve(send_body=False)

    return SubscriptionHandler


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Mihomo EasyTier subscription server")
    parser.add_argument("--config-template", required=True, type=Path)
    parser.add_argument("--proxies-file", required=True, type=Path)
    parser.add_argument("--allowed-cidr", required=True)
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=18080)
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    allowed_network = ipaddress.ip_network(args.allowed_cidr, strict=False)
    payloads = build_payloads(args.config_template, args.proxies_file)
    handler = make_handler(payloads, allowed_network)
    server = ThreadingHTTPServer((args.host, args.port), handler)
    print(
        f"mihomo-sub listening on {args.host}:{args.port} (allowed: {allowed_network}, loopback)",
        flush=True,
    )
    server.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
