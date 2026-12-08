# TODO

一次性清理项：做完即删条目。不需要长期维护的事项不写在这里。

## zellij 0.46.0 会忽略不带命令的 `new-pane --cwd`

- **为什么**：0.46.0 里 `zellij action new-pane --cwd <dir>`（不带命令）把 pane 开在
  焦点 pane 的目录，而不是给定的目录；0.46.1（2026-11-24，zellij-org/zellij#5961）
  才修。当前 nixpkgs（2026-11-30）仍带 0.46.0。
- **现状**：`units/pi/extensions/subagents` 已经不依赖它——subagent pane 现在以
  `bash <launch script>` 作为进程（带命令时 `--cwd` 正常生效），启动脚本自己也 `cd`。
- **触发条件**：`nix eval` 出的 zellij ≥ 0.46.1 进锁。
- **怎么确认**：

  ```bash
  zellij action new-pane --name cwdprobe --cwd /tmp
  zellij action list-panes --json --state | grep -o '"pane_cwd": "[^"]*"'
  ```

  开出来的 pane 的 `pane_cwd` 是 `/tmp` 即已修复。
- **怎么改**：确认后可以删掉启动脚本里那句显式 `cd`（保留也无害，删掉能少一次 shell 切换）。

## Darwin 侧三处需要上机核实的问题

- **为什么**：三处都无法在 Linux 上验证，且都会在 macbook 上安静地失效。
  1. `units/sshd/system.nix:9-15` 的 `Match` 块经 `extraConfig` 落到
     `sshd_config.d/100-nix-darwin.conf`。OpenSSH 规定 `Match` 之后的所有指令都属于该块；
     如果 macOS 的 `sshd_config` 把 `Include sshd_config.d/*` 放在开头，Apple 自己的
     HostKey/Subsystem/UsePAM 会被吞掉。
  2. `units/kanata/darwin.nix:38` 在 `postActivation` 里把 Manager.app 拷到
     `/Applications/.Nix-Karabiner`，而 agent 在 `userLaunchd` 阶段已经加载，首次 switch
     时路径还不存在。
  3. `units/tailscale/darwin.nix` 的自动登录 job 没有 `restartUnits` 等价机制，
     轮换 preauth key 后 macbook 不会重连（tianxuan 会）。
- **怎么确认**：macbook 上 `sudo sshd -T >/dev/null`（报错即 Match 位置有问题）；
  `sudo launchctl list | grep karabiner` 看首次 switch 后 agent 是否加载成功。
- **怎么改**：sshd 的 `Match` 从 drop-in 里挪走或改成只对 NixOS 生效；kanata 的应用拷贝
  提到 `userLaunchd` 之前，或让 agent 等待文件出现；tailscale 用 launchd 的
  `restartTriggers`（或轮换后手动 `launchctl kickstart`）。

## 结构 lint 的绕过面与 R3 覆盖缺口

- **为什么**：`scripts/lint-structure.py` 的四条规则都有明确的语法层绕过方式：
  R1 只认字面量 `host` 且只拦 `==`/`!=`（`let h = host;` 或 `builtins.elem hostname [...]`
  可过）；R2 不认 `args.host`（`{...}@args:` 形式）；R4 遇到非字面量 `mkOption` 参数
  直接跳过；R3 只扫 `hosts/*/knobs.nix`，`hosts/*/system.nix` 不受任何约束。
- **现状**：实际代码里没人这样写，所以这是"未来自己会踩"的问题。R3 的缺口最实际：
  删掉 keyd 之前 `hosts/tianxuan/system.nix` 里就有软件配置，lint 一声不响。
- **怎么改**：只补 R3 对 `hosts/*/system.nix` 的检查（允许 `sops`、`boot`、`services`
  的机器事实，拒绝与 `zine.*` 无关的软件选择），其余三条留作记录。

## Secret 侧的遗留

- **为什么**：
  1. `/var/lib/sops-nix/key.txt` 是手工复制、无备份；丢失后 tianxuan 与 macbook 的
     secret 全部无法解密。
  2. `secrets/tianxuan.yaml` 是空占位（没有模块以它为 `sopsFile`）。保留它意味着
     `.sops.yaml` 里多一条无人使用的 creation rule。
  3. aliyun 上 atuin 与 vaultwarden 的注册开关都是 false，需确认首个账号确实已存在
     （`atuin register` 与 Vaultwarden 登录页各试一次）。
- **怎么改**：key.txt 加一份离线备份并在 `docs/secrets.md` 写明恢复步骤；首个 tianxuan
  系统级 secret 出现时再决定 `tianxuan.yaml` 的去留（现在删掉，下次要新建一个空占位）；
  确认账号状态。

## 零散清理

- **为什么**：
  `units/kitty` 链进配置目录的 `dank-tabs.conf`/`dank-theme.conf` 没有被
  `include`，且配色与 `themeFile = "Catppuccin-Macchiato"` 冲突；要不要启用它们取决
  于想用哪套配色，不是纯清理。
  `units/codegraph/update.sh` 维护 4 个平台的 hash，但 CI 只验证 x86_64-linux，
  darwin 与 arm64 的坏 hash 会静默合入。
- **怎么改**：kitty 二选一（删掉两个文件，或在 `settings` 里 `include` 并换掉 themeFile）；
  codegraph 给 darwin-arm64 加一条 CI 构建（macos runner），或把 `meta.platforms` 收窄
  到实际验证的两个平台。

## pi-pstack：statechart 的自测语料没有依赖

- **为什么**：`statechart` 技能的测试语料随上游一起搬到了
  `units/pi/extensions/pi-pstack/pstack/`（Nix store，只读），但它的
  `package.json` 需要 `fast-check`，Nix store 里没有 `node_modules`。技能里要求跑
  `npm test` 的步骤在只读路径上无法先安装。
- **怎么改**：要么给这棵树在 Nix 里建 `node_modules`（像 `pi-fff` 那样用
  `buildNpmPackage`），要么在适配层把测试步骤改成先复制到可写目录。

## pi-pstack：角色表是运行时状态

- **为什么**：`/skill:setup-pstack` 会把角色表写到 `~/.pi/agent/pstack-models.md`，
  它不由 Nix 管理，重装或换机后要重跑。
- **怎么改**：如果角色映射稳定下来，可以改成 `zine.pi.pstack.roles` 选项，由
  home-manager 生成同一份文件，技能只在文件缺失时提示。

## 手写技能集退场后的缺口

- **为什么**：`skills/` 这棵手写技能树已删除，pi 的技能全部来自 `pi-pstack` 的上游树。
  旧树里 38 个技能在上游没有对应物（`research`、`wizard`、`jujutsu`、`code-review`、
  `pr`、`security-and-hardening`、`domain-modeling`、`wayfinder`、`novix-worktrace-agent`
  等），现在只存在于 `5a8ff56` 的提交历史里。
- **怎么改**：用到哪个就从 `git show 5a8ff56:skills/<分类>/<name>/` 捞回来，按 pstack
  的扁平目录形态放进 `units/pi/extensions/pi-pstack/pstack/skills/`（并在
  `scripts/vendor.py` 里排除它，避免下次 vendor 冲掉），或作为 `skills.patch` 单独维护。

## 桌面上的 pinentry 依赖合成器导入 WAYLAND_DISPLAY

- **为什么**：`units/gnupg` 在 `gui` 标签的 host 上把 pinentry 换成 Qt 版，它
  需要 `WAYLAND_DISPLAY` 出现在 gpg-agent（systemd user 服务）的环境里。WSL 上由该模块
  写死 `wayland-0`，桌面上只能靠合成器自己 `systemctl --user import-environment`；
  Umbriel 是否已导入，改这条时手上只有 WSL 机器，没法验证。
- **怎么改**：在 tianxuan 上跑 `systemctl --user show-environment | grep WAYLAND_DISPLAY`。
  若缺失，在 Umbriel 的会话启动里补 import-environment，或让 `programs.umbriel` 的模块
  负责导入。

## form / profile 在 import-as-enable 之后没有消费方

- **为什么**：改成「列出即启用」后，`host.form` 与 `host.profile` 在模块里已经没有读者，
  只剩 `lib/mkSystem.nix` 构造它们与文档描述。它们仍然描述机器（pc / server / work），
  但没有任何代码会因写错而后悔，这与当初删掉的 `tags` 是同一种状态。
- **现状**：`checks.x86_64-linux.host-metadata` 仍强制检查字段存在，所以字段缺失会失败；
  但「这台机器是不是 server」已经不影响任何派生。
- **怎么改**：二选一并写进 `GLOSSARY.md`。一是删掉两条轴，inventory 只留 `platform` 与
  `facts`；二是给它们一个真实消费者，例如 `deploy.nodes` 按 `form = "server"` 过滤，
  或 CI 矩阵按 `profile` 决定是否构建整机闭包。

## units/zen-browser 声明了 mimeApps 却没开 enable

- **为什么**：`units/zen-browser/user.nix` 写 `xdg.mimeApps.defaultApplications` 与
  `associations.added`，但不设 `xdg.mimeApps.enable`，要靠另外五个 unit（dolphin / imv /
  mpv / qbittorrent / zathura）里的 `enable = true` 才写出 `mimeapps.list`。
  work-hp-laptop 与 macbook-air-01 只列 zen-browser、没有那五个 unit，这两台机上「浏览器
  是默认程序」的声明不落地。
- **怎么改**：把那段换成 `xdg.mimeApps = extraLibs.mimeDefaults {app = defaultBrowser; types = browserMimeTypes;};`
  （helper 自带 `enable = true`），或在 zen-browser 里显式补 `xdg.mimeApps.enable = true`。

## lint-structure.py 的 R1 文案指向已不存在的 host.hasTag

- **为什么**：`scripts/lint-structure.py` 的文件头与 R1 报错都写「差异应写成
  `host.hasTag "<tag>"`」，但 `lib/host-axes.nix` 里 `tags` 轴已经删掉，只剩
  `platform` / `form` / `profile` 与 `facts`。文案把人指向一个求值期报 attribute missing 的写法。
- **怎么改**：改 R1 的提示与 docstring，只留 `host.platform` / `host.form` / `host.profile`
  / `host.facts`；`scripts/test-lint-structure.py` 里若有断言该文案，一并改。
