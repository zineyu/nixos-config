# TODO

一次性清理项：做完即删条目。不需要长期维护的事项不写在这里。

## 决定 `facts.displays` 的去向

- **为什么**：`inventory.nix` 里 tianxuan 条目的 `displays`（输出名、分辨率、刷新率、
  scale）目前没有任何模块读取——没有模块消费它，`mkHost` 只强制 `facts.gpu`，结构 lint 也不校验
  它。注释写的是
  “只记录事实，不据此生成 niri 配置”，因此它现在是纯文档数据，却看起来像机器事实。
- **两条出路**：一是让它成为 knob 的默认值（niri 输出布局或 `zine.programs.*` 的默认
  参数），二是删掉字段并把注释改成 `gpu` 必填。二选一之前不要新增第三台带 displays 的
  主机，否则又多一份无人读取的数据。

## dbx-desktop 的 `repair_fods` 只修真正失效的那条 FOD

- **为什么**：`pkgs/dbx-desktop/update.sh` 的 `repair_fods` 无条件对 `src` 与
  `pnpmDeps` 各做一次「置 fake hash → 重建 → 解析 got:」，而 `fix_fod_hash` 必然绕过
  缓存：即使只有 `cargoDeps`（Cargo vendor 目录）失效——上游改 Cargo.lock 的常见
  情形——也会重新下载全部 pnpm 依赖，单次约 10-15 分钟。`update-pkgs.yml` 的 `update`
  job 的 budget 被这种全量重建吃掉了大半（这也是它从 60 分钟涨到 120 分钟的原因之一）。
- **怎么改**：先 `nix build .#dbx-desktop.src --no-link`（`pnpmDeps` 同理）判断是否真的
  失效，只在失败时才走 `fix_fod_hash`；`nix build .#dbx-desktop` 的首个失败点也可以用来
  只修那一条。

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
