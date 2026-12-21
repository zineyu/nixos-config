#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

nix flake update >&2

rev=$(curl -fsSL --retry 3 --retry-delay 2 https://channels.nixos.org/nixos-unstable/git-revision)
nix flake lock --override-input nixpkgs "github:NixOS/nixpkgs/$rev" >&2

echo "$rev"
