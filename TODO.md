# TODO

一次性清理项：做完即删条目。不需要长期维护的事项不写在这里。

## 决定 `facts.displays` 的去向

- **为什么**：`inventory.nix` 里 tianxuan 条目的 `displays`（输出名、分辨率、刷新率、
  scale）目前没有任何模块读取——没有模块消费它，R5 也只校验 `facts.gpu`。注释写的是
  “只记录事实，不据此生成 niri 配置”，因此它现在是纯文档数据，却看起来像机器事实。
- **两条出路**：一是让它成为 knob 的默认值（niri 输出布局或 `zine.programs.*` 的默认
  参数），二是删掉字段并把注释改成 `gpu` 必填。二选一之前不要新增第三台带 displays 的
  主机，否则又多一份无人读取的数据。

## 等 nix-update ≥ 1.17.0，删掉 `lib/mkUpdateScript.nix` 里的 prefetch

- **为什么**：Nix 2.35 起 `nix flake metadata` 只报告 flake 源的 store 路径、不再真的复制
  （lazy trees），nix-update ≤ 1.16 因此在求值阶段就报
  `opening file "/nix/store/…-source": No such file or directory`（Mic92/nix-update#687）——
  包已经是最新版本也一样失败。当前 lock 里的 nixpkgs（nixos-unstable 频道 rev `2786a2a`，
  2026-11-21）仍带 1.16.0，所以 `breezex-cursor` / `jj-bond` / `rime-flypy` / `squirrel`
  的 updateScript 先用一行 `nix flake prefetch` 把工作树落盘兜住。
- **触发条件**：nixpkgs 里的 nix-update ≥ 1.17.0（nixpkgs commit `d164824ab9f0`，
  2026-11-22，nix-update 自己改用了 `nix flake prefetch`）。频道 rev 越过该 commit 后，
  `update.yml` 的日常 lock 更新就会把它带进来。
- **怎么确认**（输出 ≥ 1.17.0 即可动手）：

  ```bash
  nix eval --raw --impure --expr \
    '(builtins.getFlake (toString ./.)).inputs.nixpkgs.legacyPackages.x86_64-linux.nix-update.version'
  ```

- **怎么改**：删掉 `lib/mkUpdateScript.nix` 里 `text` 中的
  `nix flake prefetch --json . >/dev/null` 一行；helper 本身保留（它仍是这四个配方的唯一
  更新入口）。改完 `nix run .#jj-bond.updateScript` 应仍以 `Not updating version, already …`
  正常退出。

## dbx-desktop 的 `repair_fods` 只修真正失效的那条 FOD

- **为什么**：`pkgs/dbx-desktop/update.sh` 的 `repair_fods` 无条件对 `src` 与
  `pnpmDeps` 各做一次「置 fake hash → 重建 → 解析 got:」，而 `fix_fod_hash` 必然绕过
  缓存：即使只有 `cargoDeps`（Cargo vendor 目录）失效——上游改 Cargo.lock 的常见
  情形——也会重新下载全部 pnpm 依赖，单次约 10-15 分钟。`update-pkgs.yml` 的 `update`
  job 的 budget 被这种全量重建吃掉了大半（这也是它从 60 分钟涨到 120 分钟的原因之一）。
- **怎么改**：先 `nix build .#dbx-desktop.src --no-link`（`pnpmDeps` 同理）判断是否真的
  失效，只在失败时才走 `fix_fod_hash`；`nix build .#dbx-desktop` 的首个失败点也可以用来
  只修那一条。

## nix-update 偶尔不刷新 `cargoHash`

- **为什么**：2026-11-29 的 update-pkgs 里 `jj-bond` 0.1.9 → 0.1.10 只更新了 `version`
  与 `src.hash`，`cargoHash` 仍是 0.1.9 的值，构建报
  `hash mismatch in fixed-output derivation '…-jj-bond-0.1.10-vendor-staging.drv'`。
  本地重放 5 次复现 1 次，属偶发：nix-update 用
  `cargoDeps.vendorStaging` 的 prefetch 求新 hash，这一步有时没有写回配方。
- **暂时对策**：`update` job 的构建验证会拦下这种配方并回退，包停在旧版本，
  `blocked` job 置红。
- **怎么改**：在 `lib/mkUpdateScript.nix` 的 `nix-update --flake` 之后加一条断言
  （例如 `nix build .#<attr>.cargoDeps.vendorStaging --no-link`），失败即让
  updateScript 退出非零，把问题暴露成本次运行失败而不是写出不可构建的配方。

## `win32yank` 的 Cargo.lock 需要手动再生

- **为什么**：上游 `equalsraf/win32yank` 不提交 `Cargo.lock`，而沙箱内 `cargo build`
  不能联网解析依赖，所以 `pkgs/win32yank/Cargo.lock` 由配方自带、靠 `postPatch`
  注入源码树。`nix-update` 只改 `version` 与 `src.hash`，不重新解析依赖；上游 bump 后若
  依赖集合变了，构建会停在 `Validating consistency between Cargo.lock and cargo-vendor-dir`。
- **暂时对策**：`update-pkgs.yml` 的构建验证会拦下这种配方并回退，包停在旧版本。
- **怎么改**：在 `passthru.updateScript` 里 `nix-update --flake` 之后加一步，用
  `cargo generate-lockfile` 对 prefetch 下来的源码重新生成 lock 并写回包目录。

## zellij 0.46.0 会忽略不带命令的 `new-pane --cwd`

- **为什么**：0.46.0 里 `zellij action new-pane --cwd <dir>`（不带命令）把 pane 开在
  焦点 pane 的目录，而不是给定的目录；0.46.1（2026-11-24，zellij-org/zellij#5961）
  才修。当前 nixpkgs（2026-11-30）仍带 0.46.0。
- **现状**：`programs/dev/pi/extensions/subagents` 已经不依赖它——subagent pane 现在以
  `bash <launch script>` 作为进程（带命令时 `--cwd` 正常生效），启动脚本自己也 `cd`。
- **触发条件**：`nix eval` 出的 zellij ≥ 0.46.1 进锁。
- **怎么确认**：

  ```bash
  zellij action new-pane --name cwdprobe --cwd /tmp
  zellij action list-panes --json --state | grep -o '"pane_cwd": "[^"]*"'
  ```

  开出来的 pane 的 `pane_cwd` 是 `/tmp` 即已修复。
- **怎么改**：确认后可以删掉启动脚本里那句显式 `cd`（保留也无害，删掉能少一次 shell 切换）。
