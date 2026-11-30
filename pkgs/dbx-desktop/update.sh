#!/usr/bin/env bash
# 更新 dbx-desktop 的 package.nix 到上游（t8y2/dbx）最新 release。
#
# hash 修复模式参考上游 .github/workflows/update-nix-pnpm-hash.yml：
#   将 FOD hash 置为 fake → nix build → 从日志解析 "got:" → 写回。
# 之所以不能直接 `nix build` 判断：FOD 的输出路径只由声明的 hash 决定（与 src
# 无关），旧 hash 的输出只要在 store / cache 里就能让构建假性通过；必须先用
# fake hash 破坏缓存键，才会真正重新抓取并暴露新 hash。
# 本脚本处理的 hash：darwin 预编译 .app、linux src、pnpmDeps、
# cargoLock.outputHashes（上游 bump Cargo.lock git 依赖时逐条修复）。
# 版本未变时也会校验构建：nixpkgs 升级 pnpm/sqlite 会让 pnpmDeps hash 失效，
# 这种情况下「无新版本 → 跳过」会让 build.yml 一直失败，故自动重建 hash。
# 通过 dbx-desktop 的 passthru.updateScript 调用：`nix run .#dbx-desktop.updateScript`
# 需在仓库检出内运行（依赖 git 定位仓库根，要求 cwd 为 flake 根目录）。
set -euo pipefail

REPO_ROOT=$(git rev-parse --show-toplevel)
# 包配方 package.nix 与更新脚本共置；脚本运行时自身位于 /nix/store，
# 因此用 git 索引按目录名唯一定位配方文件。
FILE_REL=$(git ls-files --full-name -- '*dbx-desktop/package.nix')
if [[ -z "$FILE_REL" || "$(wc -l <<<"$FILE_REL")" -ne 1 ]]; then
  echo "error: 无法唯一定位 dbx-desktop 的 package.nix（git ls-files 结果: ${FILE_REL:-空}）" >&2
  exit 1
fi
FILE="$REPO_ROOT/$FILE_REL"
FLAKE_ROOT="$REPO_ROOT"
REPO="t8y2/dbx"
FAKE_HASH="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

# 用 fake hash 强制重建 FOD，从失败日志解析 got: 并写回 FILE。
# 参数：flake attr 路径、该 hash 在 FILE 中的定位正则（匹配到 `hash = "` 之前）。
fix_fod_hash() {
  local attr="$1" anchor="$2"
  local log got
  perl -0pi -e "s|(${anchor}hash = \")sha256-[^\"]+|\${1}${FAKE_HASH}|" "$FILE"
  log=$(mktemp)
  if nix build "$FLAKE_ROOT#$attr" --no-link --print-build-logs >"$log" 2>&1; then
    echo "error: $attr 在 fake hash 下意外构建成功" >&2
    rm -f "$log"
    exit 1
  fi
  # `|| true`：构建失败原因不是 hash 不匹配时（例如 pnpm 报
  # ERR_PNPM_LOCKFILE_CONFIG_MISMATCH）日志里没有 got:，若让 pipeline 的
  # 非零状态漏出，set -e 会在打印错误前就静默退出。
  got=$(grep -oE 'got:[[:space:]]*sha256-[A-Za-z0-9+/=]+' "$log" | tail -1 | grep -oE 'sha256-[A-Za-z0-9+/=]+' || true)
  if [[ -z "$got" ]]; then
    echo "error: 无法从构建日志解析 $attr 的新 hash" >&2
    cat "$log" >&2
    rm -f "$log"
    exit 1
  fi
  rm -f "$log"
  perl -0pi -e "s|(${anchor}hash = \")${FAKE_HASH}|\${1}${got}|" "$FILE"
  echo "$attr hash -> $got"
}

# 列出 Cargo.lock 里 git 依赖的 outputHashes 键与 source（每行 "键<TAB>source"）。
# nixpkgs 的 importCargoLock 用 "name-version" 索引 outputHashes
# （pkgs/build-support/rust/import-cargo-lock.nix 的 nameGitSha）。
cargo_git_deps() {
  awk '
    function flush() {
      if (name != "" && source ~ /^git\+/) print name "-" version "\t" source
      name = ""; version = ""; source = ""
    }
    /^\[\[package\]\]$/ { flush(); next }
    /^name = /    { name = $0;    sub(/^name = "/, "", name);       sub(/"$/, "", name) }
    /^version = / { version = $0; sub(/^version = "/, "", version);  sub(/"$/, "", version) }
    /^source = /  { source = $0;  sub(/^source = "/, "", source);    sub(/"$/, "", source) }
    END { flush() }
  ' "$1"
}

# 把构建日志里的 FOD drv 名映射到 package.nix 的 outputHashes 键。
# drv 名是 fetchgit 的 "<名字>-<rev 前 7 位>"，名字可能是 crate 名
# （mysql_async-4cd84d8），也可能是仓库名（tokio-postgres-gaussdb-5aee0b0，同一
# checkout 的 3 个 crate 共用一个 rev），而键是 Cargo.lock 的 "<crate>-<version>"
# （mysql_async-0.37.0）。直接把 drv 名当键会让写回静默失效，留下旧 hash。
output_hash_key() {
  local drv="$1" lockfile="$2" file="$3"
  local key source crate shortrev pass i
  local keys=() sources=() cand_keys=() cand_sources=()
  while IFS=$'\t' read -r key source; do
    [[ -z "$key" ]] && continue
    # drv 名本身就是 name-version 时直接用
    if [[ "$key" == "$drv" ]]; then
      printf '%s\n' "$key"
      return 0
    fi
    keys+=("$key")
    sources+=("$source")
  done < <(cargo_git_deps "$lockfile")

  shortrev=$(grep -oE '[0-9a-f]{7,}$' <<<"$drv" || true)
  crate=$(sed -E 's/-[0-9a-f]{7,}$//' <<<"$drv")
  # 先按 rev 前缀认 checkout，认不出退回到 crate 名前缀
  for pass in rev crate; do
    for i in "${!keys[@]}"; do
      if [[ "$pass" == rev ]]; then
        [[ -n "$shortrev" && "${sources[$i]}" == *"$shortrev"* ]] || continue
      else
        [[ "${keys[$i]}" == "$crate"-* ]] || continue
      fi
      cand_keys+=("${keys[$i]}")
      cand_sources+=("${sources[$i]}")
    done
    if (( ${#cand_keys[@]} > 0 )); then
      break
    fi
  done

  if (( ${#cand_keys[@]} == 0 )); then
    echo "error: 无法把 $drv 映射到 cargoLock.outputHashes 键（Cargo.lock 里没有匹配的 git 依赖）" >&2
    return 1
  fi
  # nixpkgs 把 outputHashes 按 rev 索引，所以候选必须是同一个 checkout，
  # 否则写回哪一条都不能确定。
  for i in "${!cand_sources[@]}"; do
    if [[ "${cand_sources[$i]}" != "${cand_sources[0]}" ]]; then
      echo "error: $drv 对应多个 checkout，无法确定 outputHashes 键（候选: ${cand_keys[*]}）" >&2
      return 1
    fi
  done
  # 同一个 checkout 的多个 crate 共用一条 hash：优先就地更新 package.nix 里
  # 已有的键，否则同一个 rev 会多出第二条（"hash specified twice"）。
  for i in "${!cand_keys[@]}"; do
    if grep -qF "\"${cand_keys[$i]}\" = \"sha256-" "$file"; then
      printf '%s\n' "${cand_keys[$i]}"
      return 0
    fi
  done
  printf '%s\n' "${cand_keys[0]}"
}

# cargoLock.outputHashes：上游 bump Cargo.lock 中的 git 依赖时，cargoDeps 的每次
# checkout 都会报一条 hash mismatch，按 Cargo.lock 反查键名后逐条写回。
fix_cargo_hashes() {
  local log drv key got lockfile before after
  # Cargo.lock 只在 src 产物里，取 outPath 再读（src 是 FOD，上一步已建好）
  lockfile="$(nix build "$FLAKE_ROOT#dbx-desktop.src" --no-link --print-out-paths)/Cargo.lock"
  if [[ ! -f "$lockfile" ]]; then
    echo "error: 取不到 dbx-desktop 的 Cargo.lock（$lockfile）" >&2
    exit 1
  fi
  for _ in $(seq 1 10); do
    log=$(mktemp)
    if nix build "$FLAKE_ROOT#dbx-desktop.cargoDeps" --no-link --print-build-logs >"$log" 2>&1; then
      rm -f "$log"
      return 0
    fi
    # `|| true` 同 fix_fod_hash：解析不到时由下面的判断打印完整日志再退出
    # 只剥掉 store 路径前缀（hash 定长 32 位），不要用贪婪的 `.*-[0-9a-z]+-`：
    # 那会把 postgres-protocol-5aee0b0 解析成 5aee0b0。
    drv=$(grep -oE "fixed-output derivation '/nix/store/[a-z0-9]+-[^']+\.drv'" "$log" \
      | head -1 \
      | sed -E "s|^.*/nix/store/[0-9a-z]{32}-||; s|\.drv'$||" || true)
    got=$(grep -oE 'got:[[:space:]]*sha256-[A-Za-z0-9+/=]+' "$log" | tail -1 | grep -oE 'sha256-[A-Za-z0-9+/=]+' || true)
    if [[ -z "$drv" || -z "$got" ]]; then
      echo "error: cargoDeps 构建失败且无法自动解析 outputHashes，需人工处理" >&2
      cat "$log" >&2
      rm -f "$log"
      exit 1
    fi
    rm -f "$log"
    key=$(output_hash_key "$drv" "$lockfile" "$FILE") || exit 1
    before=$(sha256sum "$FILE" | cut -d' ' -f1)
    perl -0pi -e "s|\Q\"$key\" = \"sha256-\E[^\"]+\";|\"$key\" = \"$got\";|" "$FILE"
    after=$(sha256sum "$FILE" | cut -d' ' -f1)
    if [[ "$before" == "$after" ]]; then
      echo "error: 写回 outputHashes[$key] 失败（$FILE 未变化）" >&2
      exit 1
    fi
    echo "cargoLock.outputHashes[$key] -> $got"
  done
  # 循环耗尽说明修复没有收敛：报错而不是静默成功（否则会提交不可构建的配方）
  echo "error: cargoDeps 连续 10 轮仍无法构建，outputHashes 修复未收敛，需人工处理" >&2
  exit 1
}

# 重建全部 FOD hash（幂等：hash 已正确时写回原值）。
# src / pnpmDeps / cargoLock.outputHashes 只属于 linux 分支，在 darwin 上既无法
# 验证也无法修复（锚点不匹配且需要交叉构建），跳过并把该事项留给 Linux 上的运行。
repair_fods() {
  if [[ "$(uname -s)" != Linux ]]; then
    echo "非 Linux 平台：跳过 linux 分支 FOD hash 重建，请在 Linux 上重跑本脚本" >&2
    return 0
  fi
  fix_fod_hash "dbx-desktop.src" 'rev = "[0-9a-f]{40}";\s*'
  fix_fod_hash "dbx-desktop.pnpmDeps" 'fetcherVersion = 4;\s*'
  fix_cargo_hashes
}

# 文件中有两处 version（darwin / linux 分支），linux 分支的为准（行尾出现更晚）
current=$(sed -n 's/^    version = "\(.*\)";$/\1/p' "$FILE" | tail -1)
latest=$(curl -sf "https://api.github.com/repos/$REPO/releases/latest" | jq -r '.tag_name' | sed 's/^v//')

if [[ -z "$latest" || "$latest" == "null" ]]; then
  echo "error: 无法获取 $REPO 的最新 release" >&2
  exit 1
fi

# release tag 与资产文件名中的版本不一定相同（例如 tag v0.6.65 的资产名为
# DBX_0.6.65-beta.20261103.1_arm64.app.tar.gz）。包版本以资产名为准，tag 仅用于解析
# commit。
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

# 解析 tag 对应的 commit（annotated tag 需用 ^{} 剥离 tag object）
rev=$(git ls-remote "https://github.com/$REPO" "refs/tags/v${latest}^{}" | cut -f1)
if [[ -z "$rev" ]]; then
  rev=$(git ls-remote "https://github.com/$REPO" "refs/tags/v${latest}" | cut -f1)
fi
if [[ -z "$rev" ]]; then
  echo "error: 无法解析 tag v${latest} 对应的 commit" >&2
  exit 1
fi

echo "dbx-desktop: $current -> $asset_version (tag v$latest, commit $rev)"

# 1) darwin 预编译 .app：fetchurl 直接下载，prefetch 即得正确 hash，无需构建
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
echo "prefetch darwin asset DBX_${asset_version}_arm64.app.tar.gz"
curl -sfL -o "$tmp" "https://github.com/$REPO/releases/download/v${latest}/DBX_${asset_version}_arm64.app.tar.gz"
darwin_hash=$(nix hash file --sri "$tmp")
rm -f "$tmp"

# 2) 更新两处 version、darwin releaseTag、darwin fetchurl hash（文件中首个 hash）、linux rev
sed -i -E "s|^    version = \"[^\"]+\";$|    version = \"${asset_version}\";|g" "$FILE"
sed -i -E "s|^    releaseTag = \"[^\"]+\";$|    releaseTag = \"${latest}\";|g" "$FILE"
perl -0pi -e "s|hash = \"sha256-[^\"]+\"|hash = \"${darwin_hash}\"|" "$FILE"
sed -i -E "s|^      rev = \"[0-9a-f]{40}\";$|      rev = \"${rev}\";|" "$FILE"

# 3) 重建 linux FOD hash（src / pnpmDeps / cargoLock.outputHashes）
repair_fods

echo "dbx-desktop 已更新到 $asset_version"
