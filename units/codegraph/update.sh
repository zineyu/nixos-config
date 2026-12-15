#!/usr/bin/env bash
# 更新 codegraph 的 package.nix（版本 + 4 平台 hash 表）。
# codegraph 的 src hash 是 hashes.${platform} 间接引用（多平台 hash 表），
# nix-update 无法处理，由本脚本维护。
# 通过 codegraph 的 passthru.updateScript 调用：`nix run .#codegraph.updateScript`
# 需在仓库检出内运行（依赖 git 定位仓库根，要求 cwd 为 flake 根目录）。
set -euo pipefail

REPO_ROOT=$(git rev-parse --show-toplevel)
# 包定义 package.nix 与更新脚本共置；脚本运行时自身位于 /nix/store，
# 因此用 git 索引按目录名唯一定位 package.nix。
FILE_REL=$(git ls-files --full-name -- '*codegraph/package.nix')
if [[ -z "$FILE_REL" || "$(wc -l <<<"$FILE_REL")" -ne 1 ]]; then
  echo "error: 无法唯一定位 codegraph 的 package.nix（git ls-files 结果: ${FILE_REL:-空}）" >&2
  exit 1
fi
FILE="$REPO_ROOT/$FILE_REL"
REPO="colbymchenry/codegraph"
PLATFORMS=(darwin-arm64 darwin-x64 linux-arm64 linux-x64)

current=$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$FILE" | head -1)
latest=$(curl -sf "https://api.github.com/repos/$REPO/releases/latest" | jq -r '.tag_name' | sed 's/^v//')

if [[ -z "$latest" || "$latest" == "null" ]]; then
  echo "error: 无法获取 $REPO 的最新 release" >&2
  exit 1
fi

# 版本未变也要校验构建：上游不发新版但 nixpkgs 升级或上游资产被替换时，
# hash 会失效。此时刷新 hash 表而不改版本号，否则 build.yml 会一直红而
# 本脚本不报错、package.nix 也没有 diff（update-pkgs 的构建验证会跳过它）。
if [[ "$current" == "$latest" ]]; then
  echo "codegraph 已是最新 ($current)，校验构建"
  if nix build "$REPO_ROOT#codegraph" --no-link --print-build-logs; then
    echo "构建验证通过，跳过更新"
    exit 0
  fi
  echo "构建失败，按 $current 重建各平台 hash"
else
  echo "codegraph: $current -> $latest"
fi

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

for platform in "${PLATFORMS[@]}"; do
  url="https://github.com/$REPO/releases/download/v${latest}/codegraph-${platform}.tar.gz"
  echo "prefetch $url"
  curl -sfL -o "$tmp" "$url"
  hash=$(nix hash file --sri "$tmp")
  sed -i "s|^    ${platform} = \"sha256-[^\"]*\";|    ${platform} = \"${hash}\";|" "$FILE"
done

sed -i "s|^  version = \"${current}\";|  version = \"${latest}\";|" "$FILE"
echo "codegraph 已更新到 $latest"
