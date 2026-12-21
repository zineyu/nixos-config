#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT=$(git rev-parse --show-toplevel)
FILE_REL=$(git ls-files --full-name -- '*dbx-desktop/package.nix')
if [[ -z "$FILE_REL" || "$(wc -l <<<"$FILE_REL")" -ne 1 ]]; then
  echo "error: 无法唯一定位 dbx-desktop 的 package.nix（git ls-files 结果: ${FILE_REL:-空}）" >&2
  exit 1
fi
FILE="$REPO_ROOT/$FILE_REL"
FLAKE_ROOT="$REPO_ROOT"
REPO="t8y2/dbx"
FAKE_HASH="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

fix_fod_hash() {
  local attr="$1" anchor="$2" field="${3:-hash}"
  local log got
  perl -0pi -e "s|(${anchor}${field} = \")sha256-[^\"]+|\${1}${FAKE_HASH}|" "$FILE"
  log=$(mktemp)
  if nix build "$FLAKE_ROOT#$attr" --no-link --print-build-logs >"$log" 2>&1; then
    echo "error: $attr 在 fake hash 下意外构建成功" >&2
    rm -f "$log"
    exit 1
  fi
  got=$(grep -oE 'got:[[:space:]]*sha256-[A-Za-z0-9+/=]+' "$log" | tail -1 | grep -oE 'sha256-[A-Za-z0-9+/=]+' || true)
  if [[ -z "$got" ]]; then
    echo "error: 无法从构建日志解析 $attr 的新 hash" >&2
    cat "$log" >&2
    rm -f "$log"
    exit 1
  fi
  rm -f "$log"
  perl -0pi -e "s|(${anchor}${field} = \")${FAKE_HASH}|\${1}${got}|" "$FILE"
  echo "$attr hash -> $got"
}

fod_broken() {
  ! nix build "$FLAKE_ROOT#$1" --no-link >/dev/null 2>&1
}

repair_fods() {
  if [[ "$(uname -s)" != Linux ]]; then
    echo "非 Linux 平台：跳过 linux 分支 FOD hash 重建，请在 Linux 上重跑本脚本" >&2
    return 0
  fi

  if fod_broken "dbx-desktop.src"; then
    fix_fod_hash "dbx-desktop.src" 'rev = "[0-9a-f]{40}";\s*'
  else
    echo "dbx-desktop.src hash 仍可用，跳过"
  fi

  if fod_broken "dbx-desktop.pnpmDeps"; then
    fix_fod_hash "dbx-desktop.pnpmDeps" 'fetcherVersion = 4;\s*'
  else
    echo "dbx-desktop.pnpmDeps hash 仍可用，跳过"
  fi

  if fod_broken "dbx-desktop.cargoDeps"; then
    fix_fod_hash "dbx-desktop.cargoDeps" 'useFetchCargoVendor = true;\s*' cargoHash
  else
    echo "dbx-desktop.cargoDeps hash 仍可用，跳过"
  fi
}

current=$(sed -n 's/^    version = "\(.*\)";$/\1/p' "$FILE" | tail -1)
latest=$(curl -sf "https://api.github.com/repos/$REPO/releases/latest" | jq -r '.tag_name' | sed 's/^v//')

if [[ -z "$latest" || "$latest" == "null" ]]; then
  echo "error: 无法获取 $REPO 的最新 release" >&2
  exit 1
fi

asset_version=$(curl -sf "https://api.github.com/repos/$REPO/releases/latest" \
  | jq -r '[.assets[].name | select(startswith("DBX_") and endswith("_arm64.app.tar.gz")) | .[4:] | rtrimstr("_arm64.app.tar.gz")] | first // ""')
if [[ -z "$asset_version" ]]; then
  echo "error: 最新 release 中找不到 DBX_<version>_arm64.app.tar.gz 资产" >&2
  exit 1
fi

if [[ "$current" == "$asset_version" ]]; then
  echo "dbx-desktop 已是最新 ($current)，校验构建"
  log=$(mktemp)
  if nix build "$FLAKE_ROOT#dbx-desktop" --no-link --print-build-logs >"$log" 2>&1; then
    rm -f "$log"
    echo "构建验证通过，跳过更新"
    exit 0
  fi
  echo "构建失败，重建 FOD hash（nixpkgs 升级 pnpm/sqlite 后旧 hash 会失效）"
  before=$(sha256sum "$FILE" | cut -d' ' -f1)
  repair_fods
  after=$(sha256sum "$FILE" | cut -d' ' -f1)
  if [[ "$before" == "$after" ]]; then
    echo "error: FOD hash 重建后无变化，构建失败原因不在 hash，需人工处理" >&2
    tail -40 "$log" >&2
    rm -f "$log"
    exit 1
  fi
  rm -f "$log"
  echo "dbx-desktop 的 package.nix 已修复，等待构建验证"
  exit 0
fi

rev=$(git ls-remote "https://github.com/$REPO" "refs/tags/v${latest}^{}" | cut -f1)
if [[ -z "$rev" ]]; then
  rev=$(git ls-remote "https://github.com/$REPO" "refs/tags/v${latest}" | cut -f1)
fi
if [[ -z "$rev" ]]; then
  echo "error: 无法解析 tag v${latest} 对应的 commit" >&2
  exit 1
fi

echo "dbx-desktop: $current -> $asset_version (tag v$latest, commit $rev)"

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
echo "prefetch darwin asset DBX_${asset_version}_arm64.app.tar.gz"
curl -sfL -o "$tmp" "https://github.com/$REPO/releases/download/v${latest}/DBX_${asset_version}_arm64.app.tar.gz"
darwin_hash=$(nix hash file --sri "$tmp")
rm -f "$tmp"

sed -i -E "s|^    version = \"[^\"]+\";$|    version = \"${asset_version}\";|g" "$FILE"
sed -i -E "s|^    releaseTag = \"[^\"]+\";$|    releaseTag = \"${latest}\";|g" "$FILE"
perl -0pi -e "s|hash = \"sha256-[^\"]+\"|hash = \"${darwin_hash}\"|" "$FILE"
sed -i -E "s|^      rev = \"[0-9a-f]{40}\";$|      rev = \"${rev}\";|" "$FILE"

repair_fods

echo "dbx-desktop 已更新到 $asset_version"
