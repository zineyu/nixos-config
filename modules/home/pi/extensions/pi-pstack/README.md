# pi-pstack

[pstack](https://github.com/cursor/plugins/tree/main/pstack) 的 pi 移植。上游是 Cursor 插件，
这里是 pi 扩展：58 个技能、2 个 subagent 定义、全部 playbook 与 references，措辞改写成 pi 的
工具名与模型引用。

## 内容

| 路径 | 作用 |
|---|---|
| `index.ts` | 扩展入口，把 `pstack/skills/` 挂进 pi 的技能目录 |
| `pstack/` | 生成的上游树，**不要手改**（见下面的同步方式） |
| `scripts/vendor.py` | 从上游生成 `pstack/`，改写表就是本次移植的全部差异 |
| `docs/harness/pi.md` | Cursor 名词 → pi 对应物的适配表，读旧文本时用 |

`pstack/agents/poteto-agent.md` 与 `comment-sicko.md` 会被 home-manager 链接到
`~/.pi/agent/agents/`，`subagents` 扩展只从那个目录（或项目的 `.pi/agents/`）读全局 agent。

## 用法

1. `pi`，然后 `/skill:setup-pstack`：探测可用模型，问一个推理预算，写
   `~/.pi/agent/pstack-models.md`。
2. 每个任务以 `/skill:poteto-mode` 开头。它按任务挑 playbook，把步骤写进 todo 列表。

只有 `setup-pstack` 会从用户的话里自动触发；其余技能要么显式 `/skill:<name>`，要么由
`poteto-mode` 在步骤需要时调用。

## 与上游的差异

`scripts/vendor.py` 里的改写表就是全部差异，按顺序做这几件事：

- 工具名：`Task` → `subagent`，`subagent_type` → `agent`，`AskQuestion` → `ask_user_question`，
  todolist → `todo` 工具。
- 模型引用：Cursor slug 换成本机 pi 模型加 `:<thinking>` 后缀，角色表从
  `~/.cursor/rules/pstack-models.mdc` 搬到 `~/.pi/agent/pstack-models.md`。
- 路径：`.cursor/skills` → `.agents/skills`，Cursor 的会话目录 → `~/.pi/agent/sessions/`。
- Cursor 独有的东西换成直白说法：`/loop` 用 `pi --continue --print` 的 shell 循环，
  cloud agent 用 `cwd` 指向的 worktree，Bugbot 换成通用的 CI 审查机器人。
- 不搬运：`skills/make-bot-ui`（整篇是 Cursor Automations 的 webhook 与密钥卡片）、
  `automations/`、`assets/`、`docs/guide`（全篇讲 Cursor 界面）、`plugin.json`。

生成之后的 `pstack/` 也要提交。脚本会拒绝生成仍残留 Cursor 名词的树，所以上游改动绕过某条
规则时会直接失败，而不是悄悄发出半 Cursor 的版本。

## 同步上游

```bash
python3 scripts/vendor.py                 # 从 GitHub 拉 REF 重新生成
python3 scripts/vendor.py --check         # CI/本地比对：磁盘上的 pstack/ 是否最新
python3 scripts/vendor.py --upstream DIR  # 用本地 cursor/plugins 检出生成
```

版本与上游 commit 记在 `pstack/upstream.json`。升级时改脚本顶部的 `REF`/`VERSION`，跑一次，
再按报错修改写表。

## 已知限制

- `pstack/` 在 Nix store 里是只读的，技能里要求「复制到项目里再改」的步骤（`reflect`）照此
  执行；`statechart` 的自测语料随树搬运，但它的 `fast-check` 依赖没有装，跑测试前要先
  `npm install`。
- 角色表是运行时状态，不由 Nix 管理，重装系统后要重跑 `/skill:setup-pstack`。
