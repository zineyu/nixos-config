#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT=$(git rev-parse --show-toplevel)
FILE_REL=$(git ls-files --full-name -- '*codegraph/package.nix')
if [[ -z "$FILE_REL" || "$(wc -l <<<"$FILE_REL")" -ne 1 ]]; then
  echo "error: 无法唯一定位 codegraph 的 package.nix（git ls-files 结果: ${FILE_REL:-空}）" >&2
  exit 1
fi
FILE="$REPO_ROOT/$FILE_REL"
REPO="colbymchenry/codegraph"
PLATFORMS=(darwin-arm64 linux-x64)

current=$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$FILE" | head -1)
latest=$(curl -sf "https://api.github.com/repos/$REPO/releases/latest" | jq -r '.tag_name' | sed 's/^v//')

if [[ -z "$latest" || "$latest" == "null" ]]; then
  echo "error: 无法获取 $REPO 的最新 release" >&2
  exit 1
fi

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
