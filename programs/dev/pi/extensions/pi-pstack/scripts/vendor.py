#!/usr/bin/env python3
"""把上游 cursor/plugins 的 pstack 插件生成成 pi 扩展里的 pstack 树。

pstack 是给 Cursor 写的：技能正文里出现 ``Task`` 工具、``subagent_type``、Cursor 的
模型 slug、``~/.cursor`` 路径和只有 Cursor 才有的功能（Bugbot、Automations、``/loop``、
Custom Modes）。这个脚本把这些名词改写成 pi 的对应物，输出到 ``pstack/``：

    python3 scripts/vendor.py                 # 从 GitHub 拉 REF 重新生成
    python3 scripts/vendor.py --upstream DIR  # 用本地 cursor/plugins 检出生成
    python3 scripts/vendor.py --check         # 只比对磁盘上的 pstack/ 是否最新

改写表就是这次移植的全部差异：读 GLOBAL_RULES / FILE_RULES / AGENT_RULES / OVERRIDES
就知道 pi 版和上游哪里不一样。改完之后 SURVIVORS 会拦下任何残留的 Cursor 名词，所以
上游改动绕过某条规则时脚本直接失败，不会悄悄发出一个半 Cursor 的树。
"""

from __future__ import annotations

import argparse
import io
import json
import re
import shutil
import stat
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXT = HERE.parent
OUT = EXT / "pstack"

REPO = "https://github.com/cursor/plugins"
REF = "dd030dda751effb4c09931ecf0179c138b1ffa58"
VERSION = "0.15.50"

# 只搬技能和 subagent 定义。automations/ 是 Cursor 后台例程，assets/ 是图标，
# docs/guide 全篇讲 Cursor 界面，plugin.json 是 Cursor 插件清单。
INCLUDE = ("skills", "agents", "LICENSE")
EXCLUDE = {
    "skills/make-bot-ui",  # Cursor Automations webhook：routine、SendToUser 密钥卡片、api2.cursor.sh
}
# Bugbot 是 Cursor 的审查机器人；在 pi 上它只是任意 CI 审查机器人。
RENAME = {
    "skills/poteto-mode/references/bugbot-triage.md": "skills/poteto-mode/references/review-bot-triage.md",
}

# 改完之后不允许残留的 Cursor 名词。第一项是正则，第二项是给人看的名字。
SURVIVORS = [
    (r"`Task`", "Cursor 的 Task 工具"),
    (r"\bTask (tool|subagent|call|spawn)", "Cursor 的 Task 工具"),
    (r"subagent_type", "Cursor 的 subagent 参数"),
    (r"run_in_background", "Cursor 的后台参数"),
    (r"cloud_base_branch", "Cursor cloud agent 参数"),
    (r' environment: "', "Cursor cloud agent 参数"),
    (r"\.cursor/", "Cursor 路径"),
    (r"pstack-models\.mdc", "Cursor 规则文件"),
    (r"claude-(opus|fable|haiku|sonnet)-[0-9]", "Cursor 模型 slug"),
    (r"gemini-4-neon", "Cursor 模型 slug"),
    (r"cursor-team-kit", "Cursor 插件"),
    (r"Bugbot|bugbot", "Cursor 的审查机器人"),
    (r"\bAskQuestion\b", "Cursor 的提问工具"),
    (r"agent-transcripts", "Cursor 的会话目录"),
    (r"\btodolist\b", "Cursor 的 todo 表述"),
    (r"generalPurpose", "Cursor 的通用 subagent 类型"),
    (r"`auto`", "Cursor 的模型别名"),
    (r"/loop", "Cursor 的循环命令"),
    (r"/deslop", "cursor-team-kit 的命令"),
    (r"/create-skill", "Cursor 的内建技能"),
    (r"control-ui|control-cli", "cursor-team-kit 的技能"),
    (r"Custom Mode", "Cursor 的模式功能"),
]

# ---------------------------------------------------------------- 全局改写

GLOBAL_RULES = [
    # ---------- 路径 ----------
    (r"~/\.cursor/rules/pstack-models\.mdc", "~/.pi/agent/pstack-models.md"),
    (r"~/\.cursor/skills/", "~/.agents/skills/"),
    (r"\.cursor/skills/", ".agents/skills/"),
    (r"~/\.cursor/plugins/", "~/.pi/agent/extensions/pi-pstack/pstack/"),
    (r"\.cursor-plugin/plugin\.json", "pstack/upstream.json"),
    # ---------- subagent 工具与参数 ----------
    (
        r"Spawn `Task` with `subagent_type: \"comment-sicko\"`",
        'Spawn a subagent with `agent: "comment-sicko"`',
    ),
    (
        r"Spawn one Task subagent with `subagent_type: generalPurpose` and `readonly: true` that",
        'Spawn one read-only subagent, `agent: "scout"` (its tool loadout has no writer), that',
    ),
    (r"`Task` subagent", "`subagent`"),
    (r"Task tool", "`subagent` tool"),
    (r"`Task` call", "`subagent` call"),
    (r"Task subagent", "subagent"),
    (r"every Task spawn", "every `subagent` spawn"),
    (r"omit Task `model`", "omit the `subagent` `model`"),
    # ---------- pi 的工具名 ----------
    (r"`AskQuestion`", "`ask_user_question`"),
    (r"\bAskQuestion\b", "`ask_user_question`"),
    (r"the todolist tool", "the `todo` tool"),
    (r"the todolist", "the `todo` list"),
    (r"a todolist", "a `todo` list"),
    (r"a chart or diagram from `/visualize`", "a chart or diagram you render yourself"),
    # ---------- 模型 slug → 本机 pi 模型引用 ----------
    (r"`claude-opus-5-5-xhigh-fast`", "`magpie/opencode-go/deepseek-v4-pro:max`"),
    (r"`claude-opus-5-5-high-fast`", "`magpie/opencode-go/deepseek-v4-pro:high`"),
    (r"`claude-opus-5-5-medium-fast`", "`magpie/opencode-go/deepseek-v4.1-flash:high`"),
    (r"`claude-opus-5-5-low-fast`", "`magpie/opencode-go/deepseek-v4.1-flash:low`"),
    (r"`claude-fable-5-2-high`", "`magpie/opencode-go/gpt-6-luna:xhigh`"),
    (r"`gemini-4-neon-xhigh`", "`magpie/opencode-go/gemini-4-hydrogen:xhigh`"),
    (r"`gemini-4-neon-high`", "`magpie/opencode-go/gemini-4-hydrogen:high`"),
    (r"`gemini-4-neon-medium`", "`magpie/opencode-go/gemini-4-hydrogen:medium`"),
    # ---------- Cursor frontmatter 字段 ----------
    # `paths:` 是 Cursor 的按文件触发表；pi 只按 description 路由，description 已写明 .ts/.tsx。
    (r"\npaths: \[\"\*\*/\*\.ts\", \"\*\*/\*\.tsx\"\]", ""),
    (r"Detects your available models and writes an always-applied rule that overrides the skill "
     r"defaults\. Use for /setup-pstack,",
     "Detects your available models and writes the role table that overrides the skill defaults. "
     "Use when the user asks for /setup-pstack,"),
    # ---------- Bugbot ----------
    (r"Bugbot triage", "Review-bot triage"),
    (r"bugbot-triage\.md", "review-bot-triage.md"),
    (r"Bugbot", "the review bot"),
]

# ---------------------------------------------------------------- 逐文件改写

FILE_RULES: dict[str, list[tuple[str, str]]] = {
    # poteto-help：安装、Custom Modes、Cursor 内建清单都是 Cursor 界面。
    "skills/poteto-help/SKILL.md": [
        (
            r"and mention once that a Custom Mode keeps it on\.",
            "and mention once that a skill attaches to one message, so each new task needs it again.",
        ),
        (
            r"1\. Install with `/add-plugin pstack` in chat, or from Customize in the sidebar\.",
            "1. This checkout already installs pstack: the extension puts `pstack/skills` in pi's skill "
            "catalog and the two agents in `~/.pi/agent/agents/`. Nothing else to install.",
        ),
        (
            r"It asks for a reasoning budget, maps a model to each role, and writes a rule\. The rule "
            r"applies to new chats",
            "It asks for a reasoning budget, maps a model to each role, and writes "
            "`~/.pi/agent/pstack-models.md`. The file applies to new sessions",
        ),
        (
            r"Installing changes nothing until the user invokes a skill\. Only `/skill:setup-pstack` "
            r"loads from the user's words\. The \[README\]\(\.\./\.\./README\.md\) and \[guide page 1\]"
            r"\(\.\./\.\./docs/guide/01-setup\.md\) have the details\.",
            "The extension changes nothing until the user invokes a skill. Only `/skill:setup-pstack` "
            "loads from the user's words. The [README](../../../README.md) and the [pi adapter]"
            "(../../../docs/harness/pi.md) have the details.",
        ),
        (
            r"A role set to `auto` or `inherit-parent` runs on the chat's model, which saves tokens when "
            r"the chat runs on Auto or a cheaper model\.",
            "A role set to `inherit-parent` runs on the chat's model, which saves tokens when the chat "
            "runs on a cheaper model.",
        ),
        (
            r"pstack is built for Cursor, and it also installs in Claude Code with `/plugin marketplace "
            r"add cursor/plugins`, then `/plugin install pstack@cursor-plugins`\. There, each command "
            r"takes a `pstack:` prefix, such as `/pstack:poteto-mode`\. The \[Claude Code adapter\]"
            r"\(\.\./\.\./docs/harness/claude-code\.md\) maps the Cursor names, and a step that needs a "
            r"Cursor-only feature, such as the review bot or Automations, is skipped with a one-line note\.",
            "pstack is written for Cursor. This tree is the pi port: the [pi adapter]"
            "(../../../docs/harness/pi.md) maps the Cursor names that survive in the skill text, and a "
            "step that needs a Cursor-only feature, such as Cursor Automations or a cloud agent, is "
            "skipped with a one-line note.",
        ),
        (
            r"Other tools can read the skills, because they use the Agent Skills format\. But most "
            r"workflow skills, including `/skill:poteto-mode`, `/skill:how`, and `/skill:teach`, spawn "
            r"Cursor subagents, some with per-role models, and Custom Modes and `/loop` are Cursor "
            r"features, so those parts may not work there\.",
            "Other tools can read the skills, because they use the Agent Skills format. The workflow "
            "skills assume pi's `subagent` tool, its `todo` tool, and the role table in "
            "`~/.pi/agent/pstack-models.md`, so those parts do not carry over unchanged.",
        ),
        (
            r"Whether `/skill:poteto-mode` stays on depends on how the user starts it:\n\n"
            r"- Enter on `/skill:poteto-mode` attaches the skill to one message\. It fades as the chat "
            r"moves on\.\n"
            r"- Option\+Enter on Mac or Alt\+Enter on Windows, or Use as Mode from the skill entry, makes "
            r"it a Custom Mode\. It stays in context every turn until the user exits the mode, and it "
            r"stays out of casual turns\.\n"
            r"- Cursor's docs list Custom Modes in the Agents Window and the CLI\. Elsewhere, start each "
            r"new task with `/skill:poteto-mode`\.\n\n"
            r"Link \[Cursor's skills docs\]\(https://cursor\.com/docs/skills\) when this comes up\. "
            r"Mid-chat, \"new task\" makes the mode match a fresh playbook\. `/skill:poteto-mode` already "
            r"uses `poteto-agent` for the subagents its playbook steps spawn\. To get the same style from "
            r"a subagent of your own, spawn it with `subagent_type: \"poteto-agent\"`\.",
            "pi has no persistent mode: a skill attaches to one message and fades, so the user starts "
            "each new task with `/skill:poteto-mode`.\n\n"
            "Mid-chat, \"new task\" makes the mode match a fresh playbook. `/skill:poteto-mode` already "
            "uses `poteto-agent` for the subagents its playbook steps spawn. To get the same style from "
            "a subagent of your own, spawn it with `agent: \"poteto-agent\"`.",
        ),
        (
            r"\| Build a page whose buttons wake a Grok Bot over a webhook \| \[`/make-bot-ui`\]"
            r"\(\.\./make-bot-ui/SKILL\.md\) \|\n",
            "",
        ),
        (
            r"Not in pstack:\n\n"
            r"- `/deslop`, `control-cli`, and `control-ui` ship in the `cursor-team-kit` plugin\.\n"
            r"- `/loop` and `/create-skill` are Cursor built-ins\.\n"
            r"- pstack has no `/orchestrate` skill\. If the slash menu shows `/orchestrate`, another "
            r"plugin provides it\.",
            "Not in pstack:\n\n"
            "- The Cursor control skills ship in a Cursor plugin and have no pi equivalent. To prove a UI "
            "or CLI change, drive it yourself and capture the evidence.\n"
            "- pi has no loop command. Drive an unattended run with `until <predicate>; do pi --continue "
            "--print '<goal>. done means <predicate>.'; done`, or keep working inside one turn.\n"
            "- pi has no skill-authoring built-in. Author skills with `writing-for-agents`.",
        ),
        (
            r"Without `/skill:poteto-mode`, a phrase such as \"babysit this pr\" can start Cursor's own "
            r"skill for the same job instead\. The Playbooks section of \[`poteto-mode`\]"
            r"\(\.\./poteto-mode/SKILL\.md\) lists every playbook\. \[Guide page 6\]"
            r"\(\.\./\.\./docs/guide/06-verify-and-ship\.md\) covers opening, babysitting, and landing a "
            r"PR\.",
            "Without `/skill:poteto-mode`, a phrase such as \"babysit this pr\" runs nothing, because pi "
            "ships no skill for the job. The Playbooks section of "
            "[`poteto-mode`](../poteto-mode/SKILL.md) lists every playbook.",
        ),
        (
            r"pstack has no planning skill\. Cursor's Plan Mode works alongside it\. For work that spans "
            r"phases or stacked PRs, asking `/skill:poteto-mode` for a plan runs the \[Multi-phase plan "
            r"playbook\]\(\.\./poteto-mode/playbooks/multi-phase-plan\.md\), which writes the plan and "
            r"doesn't implement it\. For a design question, the Prototype playbook or `/skill:architect` "
            r"settles it in code first\.",
            "pstack has no planning skill. For work that spans phases or stacked PRs, asking "
            "`/skill:poteto-mode` for a plan runs the [Multi-phase plan playbook]"
            "(../poteto-mode/playbooks/multi-phase-plan.md), which writes the plan and doesn't implement "
            "it. For a design question, the Prototype playbook or `/skill:architect` settles it in code "
            "first.",
        ),
        (
            r"Typing `/principle-<name>` still loads one on demand\. \[Guide page 8\]"
            r"\(\.\./\.\./docs/guide/08-principles\.md\) lists them\.",
            "Typing `/skill:principle-<name>` still loads one on demand.",
        ),
        (
            r"\| The mode stopped applying after a few turns \| It was started with Enter\. Start it as a "
            r"Custom Mode, or start each task with `/skill:poteto-mode`\. \|",
            "| The mode stopped applying after a few turns | pi attaches a skill to one message. Start "
            "each task with `/skill:poteto-mode`. |",
        ),
        (
            r"\| Parallel agents overwrote each other \| Give each agent its own worktree, or run them as "
            r"cloud agents, which each get their own machine\. \|",
            "| Parallel agents overwrote each other | Give each agent its own worktree and pass it as the "
            "`subagent` tool's `cwd`. |",
        ),
        (
            r"\| An overnight run moved but finished nothing \| `/loop` needs a check that can pass or "
            r"fail, not a duration\. See \[guide page 7\]\(\.\./\.\./docs/guide/07-overnight\.md\)\. \|",
            "| An overnight run moved but finished nothing | An unattended run needs a check that can "
            "pass or fail, not a duration. See the Autonomous run playbook. |",
        ),
        (
            r"\[Guide page 2\]\(\.\./\.\./docs/guide/02-poteto-mode\.md\) has examples\.",
            "The Playbooks section of [`poteto-mode`](../poteto-mode/SKILL.md) has the full list.",
        ),
        (
            r"This file maps questions to the skills and guide pages that hold the answers\.",
            "This file maps questions to the skills and references that hold the answers.",
        ),
        (
            r"\[Guide page 9\]\(\.\./\.\./docs/guide/09-make-it-yours\.md\) covers each of these\.",
            "",
        ),
        (
            r"`/poteto-mode write a skill for <workflow>` runs the authoring playbook\.",
            "`/skill:poteto-mode write a skill for <workflow>` runs the authoring playbook.",
        ),
        (
            r"For a run that drifts, \[`references/prompting\.md`\]\(references/prompting\.md\) has "
            r"one-line steers\. \[Guide page 10\]\(\.\./\.\./docs/guide/10-recipes-and-pitfalls\.md\) has "
            r"more pitfalls and the recipes worth copying\.",
            "For a run that drifts, [`references/prompting.md`](references/prompting.md) has one-line "
            "steers. [`references/recipes.md`](references/recipes.md) has the recipes worth copying.",
        ),
    ],
    "skills/poteto-help/references/prompting.md": [
        (r"give `/loop` that predicate", "give the loop that predicate"),
    ],
    "skills/poteto-help/references/recipes.md": [
        (
            r"don't ask me before committing\. /loop until done\.",
            "don't ask me before committing. keep going until done.",
        ),
    ],
    # poteto-mode：Custom Modes、cursor-team-kit、模型段与运行方式。
    "skills/poteto-mode/SKILL.md": [
        (
            r"disable-model-invocation: true\nicon: crown\ncolor: yellow\n",
            "disable-model-invocation: true\n",
        ),
        (
            r"- Before commit → `/deslop` from the `cursor-team-kit` plugin\. Before review → "
            r"\*\*no-comments\*\*\.",
            "- Before commit → **unslop** over the message and **no-comments** over the diff. "
            "Cursor ships one command that does both; pi has none.",
        ),
        (
            r"- Shipping UI / IDE / CLI → `control-ui` or `control-cli` from `cursor-team-kit`\.",
            "- Shipping UI / IDE / CLI → there is no prebuilt control skill here. Drive the thing "
            "yourself and capture the evidence the **prove-it-works** principle asks for.",
        ),
        (
            r"- PR status → the \*\*Babysit\*\* playbook, not Cursor's built-in babysit skill\. Landing "
            r"a green stack → the \*\*Shipping\*\* playbook\.",
            "- PR status → the **Babysit** playbook, because pi has no built-in babysit. Landing a green "
            "stack → the **Shipping** playbook.",
        ),
        (
            r"- Starting any agent, whether a subagent or a Project worker →",
            "- Starting any agent, whether a `subagent` spawn or one you resume later →",
        ),
        (
            r"\*\*Use `subagent_type: \"poteto-agent\"` for any subagent you spawn directly inside a "
            r"playbook step\.\*\* The chat that receives `/skill:poteto-mode` runs the playbook itself\. "
            r"Routed workflow skills \(`interrogate`, `swarm`\) set their own `subagent_type`\. Respect "
            r"it\.",
            "**Use `agent: \"poteto-agent\"` for any subagent you spawn directly inside a playbook "
            "step.** The chat that receives `/skill:poteto-mode` runs the playbook itself. Routed "
            "workflow skills (`interrogate`, `swarm`) name their own `agent`. Respect it.",
        ),
        (
            r"\*\*Defaults for every `subagent` call\.\*\* `run_in_background: true`, agent mode "
            r"\(readonly strips MCP\), file pointers not inlined context, and an explicit model per role, "
            r"Project workers included\. `/skill:setup-pstack` writes `~/\.pi/agent/pstack-models\.md`, "
            r"whose per-role lines override the defaults below and the role models in the routed skills "
            r"\(`arena`, `swarm`, `interrogate`\)\. A role with no line keeps its default\. A line of "
            r"`inherit-parent` or `auto` runs the role on the parent model, so omit `model` and spawn "
            r"`generalPurpose`, because `poteto-agent` defaults to Opus 5\.5\. Each code playbook reads "
            r"its own line \(`feature, refactoring`, `bug-fix`, `perf-issue`, or `hillclimb`\), prose "
            r"and judgment read `judgment and prose`, and trivial mechanical edits read `swarm "
            r"workers`\. If the rule has no `# defaults: 3` line, an older setup wrote it\. Keep honoring "
            r"its lines, and tell the user once per session to rerun `/skill:setup-pstack`\.",
            "**Defaults for every `subagent` call.** No background flag (pi subagents always run "
            "detached and deliver their result back as a steer message), file pointers rather than "
            "inlined context, and an explicit model per role. `/skill:setup-pstack` writes "
            "`~/.pi/agent/pstack-models.md`, whose per-role lines override the defaults below and the "
            "role models in the routed skills (`arena`, `swarm`, `interrogate`). A role with no line "
            "keeps its default. A line of `inherit-parent` runs the role on the parent model, so omit "
            "`model`. Each code playbook reads its own line (`feature, refactoring`, `bug-fix`, "
            "`perf-issue`, or `hillclimb`), prose and judgment read `judgment and prose`, and trivial "
            "mechanical edits read `swarm workers`. If the file has no `# defaults: 3` line, an older "
            "setup wrote it. Keep honoring its lines, and tell the user once per session to rerun "
            "`/skill:setup-pstack`.",
        ),
        (
            r"- Code, prose, and judgment: `magpie/opencode-go/deepseek-v4-pro:max`\.\n"
            r"- Trivial mechanical edits: `magpie/opencode-go/deepseek-v4-pro:high`\.\n"
            r"- Diverse review and design panels: one runner each on "
            r"`magpie/opencode-go/gpt-6-luna:xhigh`, `magpie/opencode-go/deepseek-v4-pro:high`, and "
            r"`magpie/opencode-go/gemini-4-hydrogen:xhigh`\.",
            "- Code: `magpie/opencode-go/deepseek-v4-pro:max`.\n"
            "- Prose and judgment: `magpie/opencode-go/gpt-6-luna:xhigh`.\n"
            "- Trivial mechanical edits: `magpie/opencode-go/deepseek-v4-pro:high`.\n"
            "- Diverse review and design panels: one runner each on "
            "`magpie/opencode-go/gpt-6-luna:xhigh`, `magpie/opencode-go/grok-4.7:xhigh`, and "
            "`magpie/opencode-go/gemini-4-hydrogen:xhigh`.",
        ),
        (
            r"\*\*Fable 5\.2 is an exception\.\*\* It runs outside a panel only when the user named it "
            r"for this task or two Opus 5\.5 xhigh runs of the same brief failed its check\. Say which\. "
            r"Difficulty alone never qualifies\.",
            "**GPT-6 Luna is the judgment exception.** It runs outside a panel only when the user named "
            "it for this task, or two DeepSeek V4 Pro max runs of the same brief failed its check. Say "
            "which. Difficulty alone never qualifies.",
        ),
        (
            r"\*\*Match the model to the job\.\*\* Start from the role's line or default, keep its "
            r"family, and set the level the job needs\. The `/skill:setup-pstack` budget sets each "
            r"role's starting level\. Panel seats keep their listed level\. Raise any other role one "
            r"step, up to xhigh, for the hardest or subtlest work, lower it one step for judgment, and "
            r"two or more steps for routine work\. No role runs above xhigh\. Opus 5\.5 always runs its "
            r"`-fast` slug\. Verification always runs on the `swarm workers` model, "
            r"`magpie/opencode-go/deepseek-v4-pro:high` by default\. A Gemini seat runs at "
            r"`magpie/opencode-go/gemini-4-hydrogen:xhigh` unless its line names another level\. If the "
            r"`subagent` tool rejects a slug, never pass it again\. Fall back to the role's line or "
            r"default, then the calling skill's fallback, then the closest valid slug of the same "
            r"family, then omit `model`\. Say so\.",
            "**Match the model to the job.** Start from the role's line or default, keep its family, "
            "and set the level the job needs. pi takes the level as the `:<thinking>` suffix on the "
            "model reference, on the ladder `max` > `xhigh` > `high` > `medium` > `low`, and clamps it "
            "to what the model supports. The `/skill:setup-pstack` budget sets each role's starting "
            "level. Panel seats keep their listed level. Raise any other role one step for the hardest "
            "or subtlest work, lower it one step for judgment, and two or more steps for routine work. "
            "No role runs above its default level. Verification always runs on the `swarm workers` "
            "model, `magpie/opencode-go/deepseek-v4-pro:high` by default. A Gemini seat runs at "
            "`magpie/opencode-go/gemini-4-hydrogen:xhigh` unless its line names another level. If the "
            "`subagent` tool rejects a model, never pass it again. Fall back to the role's line or "
            "default, then the calling skill's fallback, then the closest valid model of the same "
            "family, then omit `model`. Say so.",
        ),
        (
            r"Copy its steps into the `todo` tool first\.",
            "Copy its steps into the `todo` list first, one `add` per step.",
        ),
        (
            r"# Poteto mode\n\n",
            "# Poteto mode\n\n"
            "In pi, read [the pi adapter](../../../docs/harness/pi.md) once per session. It maps the "
            "Cursor names that survive in this text, names the agent profiles, and lists the "
            "Cursor-only steps to skip.\n\n",
        ),

    ],
    # 面板与并行：Cursor 的模型族判定、cloud agent 参数都换掉。
    "skills/arena/SKILL.md": [
        (
            r"3\. Pick the runners from the `arena runners` line in `~/.pi/agent/pstack-models\.md`, by "
            r"default `magpie/opencode-go/gpt-6-luna:xhigh`, "
            r"`magpie/opencode-go/deepseek-v4-pro:high`, and "
            r"`magpie/opencode-go/gemini-4-hydrogen:xhigh`\. An `auto` or `inherit-parent` entry is the "
            r"parent model, so omit `model` and spawn `generalPurpose`\. If the `subagent` tool rejects "
            r"a slug, use the nearest valid slug of the same family or drop the seat, keep at least two "
            r"runners, and say so\. Families go by prefix, and the longest match wins: `claude-fable-\*`, "
            r"`claude-\*`, and `gemini-\*`, after dropping a leading `cursor-`\. Any other slug's family "
            r"is its text before the first hyphen\. Spawn more for multiple design directions, and "
            r"repeat one model when the work is generation-bound, not judgment-sensitive\. Pick each "
            r"subagent's reasoning level per the Subagents section of the \*\*poteto-mode\*\* skill\.",
            "3. Pick the runners from the `arena runners` line in `~/.pi/agent/pstack-models.md`, by "
            "default `magpie/opencode-go/gpt-6-luna:xhigh`, "
            "`magpie/opencode-go/grok-4.7:xhigh`, and "
            "`magpie/opencode-go/gemini-4-hydrogen:xhigh`. An `inherit-parent` entry is the parent "
            "model, so omit `model`. If the `subagent` tool rejects a model, use the nearest valid "
            "model of the same family or drop the seat, keep at least two runners, and say so. A "
            "model's family is its last path segment up to the first hyphen, so "
            "`magpie/opencode-go/gemini-4-hydrogen:xhigh` is `gemini`. Spawn more for multiple design "
            "directions, and repeat one model when the work is generation-bound, not "
            "judgment-sensitive. Pick each subagent's level per the Subagents section of the "
            "**poteto-mode** skill.",
        ),
        (
            r"Spawn all N subagents in one message with `run_in_background: true`, each with the task",
            "Spawn all N subagents in one message with the `subagent` tool, each with the task",
        ),
        (
            r"After all Phase B candidates complete, spawn one readonly judge from the `arena "
            r"cross-judge pool` line in `~/.pi/agent/pstack-models\.md`, by default "
            r"`magpie/opencode-go/deepseek-v4-pro:high`, `magpie/opencode-go/gemini-4-hydrogen:xhigh`\. "
            r"The judge is never from the parent's vendor, and Fable counts as Claude for that check, "
            r"so use the first entry from another vendor\. An `auto` or `inherit-parent` entry is the "
            r"parent model\. If you do not know the parent's model, use the first real slug and say that "
            r"the vendor check did not run\. If the `subagent` tool rejects a slug, use the nearest "
            r"valid slug of the same family, then the next such entry, or skip the judge, and say so\.",
            "After all Phase B candidates complete, spawn one read-only judge, `agent: \"scout\"`, "
            "from the `arena cross-judge pool` line in `~/.pi/agent/pstack-models.md`, by default "
            "`magpie/opencode-go/grok-4.7:xhigh`, "
            "`magpie/opencode-go/gemini-4-hydrogen:xhigh`. The judge is never from the parent's family, "
            "so use the first entry from another family. An `inherit-parent` entry is the parent model, "
            "so it never judges. If you do not know the parent's model, use the first real model and "
            "say that the family check did not run. If the `subagent` tool rejects a model, use the "
            "nearest valid model of the same family, then the next such entry, or skip the judge, and "
            "say so.",
        ),
    ],
    "skills/swarm/SKILL.md": [
        (
            r"3\. Pick the worker model from the `swarm workers` line in "
            r"`~/.pi/agent/pstack-models\.md`\. If the rule or that line is missing, use "
            r"`magpie/opencode-go/deepseek-v4-pro:high`\. For `auto` or `inherit-parent`, omit `model` "
            r"so the workers run on the parent model\. If the `subagent` tool rejects a slug, use the "
            r"default and say so\. If it rejects the default, use the closest valid slug of the same "
            r"family from its error message\. For a model race, name each arm's model up front\. Pick "
            r"each subagent's reasoning level for the job, per the Subagents section of the "
            r"\*\*poteto-mode\*\* skill\.",
            "3. Pick the worker model from the `swarm workers` line in "
            "`~/.pi/agent/pstack-models.md`. If the file or that line is missing, use "
            "`magpie/opencode-go/deepseek-v4-pro:high`. For `inherit-parent`, omit `model` so the "
            "workers run on the parent model. If the `subagent` tool rejects a model, use the default "
            "and say so. If it rejects the default, use the closest valid model of the same family "
            "from its error message. For a model race, name each arm's model up front. Pick each "
            "subagent's level for the job, per the Subagents section of the **poteto-mode** skill.",
        ),
        (
            r"Spawn all N workers in one message with `subagent_type: generalPurpose`, `environment: "
            r"\"cloud\"`, `run_in_background: true`, and the step 3 model, left unset for `auto` or "
            r"`inherit-parent`\. Use `environment: \"local\"` only when the worker needs access to "
            r"something on the user's computer\.",
            "Spawn all N workers in one message with the `subagent` tool, `agent: \"worker\"`, the step "
            "3 model (left unset for `inherit-parent`), and `cwd` pointing at a git worktree you created "
            "for that worker, so workers cannot overwrite each other. Share the working tree only when "
            "the worker needs access to something on the user's computer.",
        ),
        (
            r"When a worker must start from a non-default pushed branch, pass `cloud_base_branch`\.",
            "When a worker must start from a non-default pushed branch, create its worktree from that "
            "branch and pass the worktree as `cwd`.",
        ),
    ],
    "skills/interrogate/SKILL.md": [
        (
            r"Copy the scope's uncommitted changes into each worktree\. Spawn each adversary as "
            r"`generalPurpose`\.",
            "Copy the scope's uncommitted changes into each worktree. Spawn each adversary as "
            "`agent: \"worker\"`.",
        ),
    ],
    "skills/no-comments/SKILL.md": [
        (
            r"1\. Spawn a subagent with `agent: \"comment-sicko\"`\. Pass the scope\.",
            "1. Spawn a subagent with `agent: \"comment-sicko\"`. Pass the scope.",
        ),
    ],
    "skills/how/SKILL.md": [
        (
            r"Spawn one read-only subagent, `agent: \"scout\"` \(its tool loadout has no writer\), that",
            "Spawn one read-only subagent, `agent: \"scout\"` (its tool loadout has no writer), that",
        ),
    ],
    # automate-me：Cursor 的 create-skill 与 Cursor 会话目录。
    "skills/automate-me/SKILL.md": [
        (
            r"This skill orchestrates three others: an inline mining pass \(see step 1\), Cursor's "
            r"built-in `create-skill` \(authoring\), and the \*\*unslop\*\* skill \(prose discipline\)\.",
            "This skill orchestrates three others: an inline mining pass (see step 1), the "
            "**writing-for-agents** skill (authoring), and the **unslop** skill (prose discipline).",
        ),
        (
            r"Use Cursor's built-in `create-skill` skill to author the skill\. Placement:",
            "Use the **writing-for-agents** skill to author the skill. Placement:",
        ),
        (
            r"Locate the active workspace's transcripts before fanning out\. The system prompt names the "
            r"workspace's `agent-transcripts/` directory\. Use only that path\. Don't glob across "
            r"`~/\.cursor/projects/\*/`\. That crosses workspace boundaries and reads private chats "
            r"from unrelated projects\.",
            "Locate the active workspace's transcripts before fanning out. They live in "
            "`~/.pi/agent/sessions/--<cwd with every / and : turned into ->--/`. Use only that "
            "directory. Don't glob across `~/.pi/agent/sessions/*/`. That crosses workspace boundaries "
            "and reads private chats from unrelated projects.",
        ),
        (
            r"`allow_multiple: true` for category questions",
            "`multiSelect: true` for category questions",
        ),
    ],
    # 会话目录与只读语义。
    "skills/recall/SKILL.md": [
        (
            r"Transcripts live at `~/\.cursor/projects/<slug>/agent-transcripts/<uuid>/<uuid>\.jsonl`, "
            r"where `<slug>` is the workspace path with the leading slash dropped and each \"\/\" "
            r"turned into \"-\" \(so `/Users/you/proj` becomes `Users-you-proj`\)\. Every line is one "
            r"chat message\.",
            "Transcripts live at `~/.pi/agent/sessions/--<slug>--/<timestamp>_<uuid>.jsonl`, where "
            "`<slug>` is the workspace path with the leading slash dropped and each \"/\" and \":\" "
            "turned into \"-\" (so `/home/you/proj` becomes `home-you-proj`, and the folder reads "
            "`--home-you-proj--`). Every line is one JSON event; the ones with `type: \"message\"` "
            "carry the chat messages.",
        ),
        (
            r"in agent mode because readonly strips MCP access",
            "with an agent that keeps MCP access",
        ),
    ],
    "skills/reflect/SKILL.md": [
        (
            r"Never edit a skill under `plugins/cache/`\. Before approval, show its destination, "
            r"`\.agents/skills/<skill>/` or `~/\.agents/skills/<skill>/`\.",
            "Never edit a skill under `~/.pi/agent/extensions/pi-pstack/pstack/`, which is a read-only "
            "Nix store path. Before approval, show its destination, `.agents/skills/<skill>/` or "
            "`~/.agents/skills/<skill>/`.",
        ),
    ],
    # 运行机制：Cursor 的 /loop、cloud agent、cursor-team-kit。
    "skills/poteto-mode/playbooks/autonomous-run.md": [
        (
            r"2\. Pick the wake mechanism using Cursor's `/loop` command \(a built-in, not a pstack "
            r"skill\)\.",
            "2. Pick the wake mechanism. pi has no loop command: either keep iterating inside one "
            "turn, or drive it headlessly with `until <predicate>; do pi --continue --print '<goal>. done means "
            "<predicate>.'; done`.",
        ),
        (
            r"Do not park reversible work for the human or use `ask_user_question`\.",
            "Do not park reversible work for the human, and do not stop to ask.",
        ),
    ],
    'skills/poteto-mode/playbooks/eval.md': [
        (
            r"Read each candidate's local transcript under the active workspace's `agent-transcripts/` directory \(the system prompt names this path\)\. Do not glob across `~/\.cursor/projects/\*/`\. That crosses workspace boundaries and reads private chats from unrelated projects\.",
            "Read each candidate's local transcript under the active workspace's pi session directory, `~/.pi/agent/sessions/--<cwd with every / and : turned into ->--/`. Do not glob across `~/.pi/agent/sessions/*/`. That crosses workspace boundaries and reads private chats from unrelated projects.",
        ),
    ],
    'skills/poteto-mode/playbooks/session-pickup.md': [
        (
            r"A local transcript under the active workspace's `agent-transcripts/` directory \(the system prompt names the path\. Do not glob across `~/\.cursor/projects/\*/`, that crosses workspace boundaries and reads private chats from unrelated projects\)",
            "A local transcript under the active workspace's pi session directory, `~/.pi/agent/sessions/--<cwd with every / and : turned into ->--/` (do not glob across `~/.pi/agent/sessions/*/`, that crosses workspace boundaries and reads private chats from unrelated projects)",
        ),
    ],
    'skills/poteto-mode/playbooks/worktree-cleanup.md': [
        (
            r"one that lives at `\.cursor/worktrees/myrepo/x`",
            "one that lives at `~/worktrees/myrepo/x`",
        ),
    ],
    'skills/show-me-your-work/SKILL.md': [
        (
            r"Read this run's transcript under the active workspace's `agent-transcripts/` directory \(the system prompt names the path\)\. Don't glob across `~/\.cursor/projects/\*/`\. That reads unrelated private chats\.",
            "Read this run's transcript under the active workspace's pi session directory, `~/.pi/agent/sessions/--<cwd with every / and : turned into ->--/`. Don't glob across `~/.pi/agent/sessions/*/`. That reads unrelated private chats.",
        ),
    ],
    "skills/poteto-mode/playbooks/visual-parity.md": [
        (r"`/loop` per component until the diff is zero", "the same comparison per component until the diff is zero"),
    ],
    "skills/poteto-mode/playbooks/shipping.md": [
        (
            r"One verifier per PR, each a Cursor cloud agent, runs the change the way a user would with "
            r"the matching control skill \(such as `control-ui` or `control-cli` from "
            r"`cursor-team-kit`\), parent against head, and posts `PASS`, `PASS\+NOTES`, or `FAIL` on "
            r"that PR\.",
            "One verifier per PR, each spawned with `agent: \"verifier\"` in its own worktree, runs the "
            "change the way a user would, parent against head, and posts `PASS`, `PASS+NOTES`, or "
            "`FAIL` on that PR.",
        ),
        (
            r"under `/loop` until it reports `COMPLETE` at the ceiling",
            "in a shell loop until it reports `COMPLETE` at the ceiling",
        ),
    ],
    "skills/poteto-mode/playbooks/autopilot-full.md": [
        (
            r"Each owner is a Cursor cloud agent that builds, opens its PR per "
            r"`playbooks/opening-a-pr.md`, proves the change on the real artifact, babysits to green "
            r"per `playbooks/babysit.md`, and merges once steps 4 and 5 clear it\.",
            "Each owner is a `subagent` spawned with `agent: \"poteto-agent\"` in its own worktree, "
            "which builds, opens its PR per `playbooks/opening-a-pr.md`, proves the change on the real "
            "artifact, babysits to green per `playbooks/babysit.md`, and merges once steps 4 and 5 "
            "clear it.",
        ),
        (
            r"through its control skill \(such as `control-ui` or `control-cli` from `cursor-team-kit`\) "
            r"or a named driver",
            "through the driver the repo names",
        ),
        (
            r"The code is ready only after the slop-strip \(the `deslop` skill from the "
            r"`cursor-team-kit` plugin \(`/deslop`\)\) and the `/skill:no-comments` pass",
            "The code is ready only after the **unslop** and **no-comments** passes",
        ),
        (
            r"On the operator's go, arm `/loop 1h` to audit until no delegated work is left",
            "On the operator's go, re-run the audit hourly with `pi --continue --print` until no "
            "delegated work is left",
        ),
    ],
    "skills/poteto-mode/playbooks/bug-fix.md": [
        (
            r"Drive a long or stubborn hunt with Cursor's `/loop` command\.",
            "Drive a long or stubborn hunt with `until <predicate>; do pi --continue --print "
            "'<goal>. done means <predicate>.'; done`.",
        ),
    ],
    "skills/poteto-mode/playbooks/opening-a-pr.md": [
        (
            r"Run `/deslop` from `cursor-team-kit` over the diff before commit\.",
            "Run **no-comments** over the diff and **unslop** over the message before commit.",
        ),
    ],
    "skills/poteto-mode/playbooks/authoring-a-skill.md": [
        (
            r"1\. Use the \*\*create-skill\*\* skill \(Cursor's built-in for authoring SKILL\.md "
            r"files\)\.",
            "1. Use the **writing-for-agents** skill, this harness's rules for authoring SKILL.md files.",
        ),
    ],
}

# ---------------------------------------------------------------- 整段重写

# setup-pstack 的步骤全部围绕 Cursor 的规则文件、slug 与 AskQuestion，按 pi 重写正文，
# 只保留上游的 frontmatter（描述触发词）。

SETUP_PSTACK_BODY = """## Steps

### 1. Detect available models

Run `pi --list-models`. Each row is one reference, `<provider>/<model>`. For each reference, read
`~/.pi/agent/models.json` and keep the keys of that model's `thinkingLevelMap` whose value is not
null: those are the levels the model accepts.

If the command fails, ask the user for their `~/.pi/agent/models.json` and read the same two fields
from it. Never write a model reference you have not confirmed is available. The alias
`inherit-parent` is always valid even though it is not a model.

### 2. Load current state

The default role-to-model mapping is the table in step 5. If `~/.pi/agent/pstack-models.md` already
exists, read it and treat its `# budget` line and its role values as the current choices. Otherwise
start from those defaults. A line whose role is not in step 5, such as `hardest tasks`, `architect
runners`, `reflect tooling`, or `why investigators`, is from a retired role. Drop it.

A rule without the `# defaults: 3` line comes from an older setup, which wrote a line for every
role. Before step 3, replace these values:

- A Cursor slug (`claude-*`, `gemini-*`, `grok-*`, `gpt-*`) in `feature, refactoring`, `bug-fix`,
  `perf-issue`, `hillclimb`, `judgment and prose`, or `swarm workers` takes the role's step 5
  default. pi cannot run a Cursor slug.
- A Cursor slug in a panel role (`arena runners`, `arena cross-judge pool`, `interrogate reviewers`)
  takes the role's step 5 list.
- A `# budget: unlimited` line becomes `large`.

Every other value is the user's choice and stays, including every `inherit-parent` value. Tell the
user which values you replaced.

### 3. Budget, map, and confirm

**(a) Ask for a budget.** Prefer `ask_user_question` over free text. Offer these three options with
these exact labels, and name the current budget when the file records one. With no file, say that
`large` matches the skill defaults.

- `large — max reasoning`
- `medium — high reasoning`
- `small — medium reasoning`

**(b) Apply it.** Build the working table from the skill defaults, and on a re-run keep any role you
changed by family, list, or `inherit-parent`. Families are the ones Phase A of the **arena** skill
defines. Each role has a target level, which is its default's level moved by the budget. `large`
keeps it, `medium` lowers it one step, and `small` lowers it two steps, on the ladder
`max` > `xhigh` > `high` > `medium` > `low`. No role runs above its default. A target at the bottom
of the ladder stays there.

The level is the `:<thinking>` suffix on the model reference, so `medium` turns
`magpie/opencode-go/gemini-4-hydrogen:xhigh` into `magpie/opencode-go/gemini-4-hydrogen:high` and
`small` turns it into `magpie/opencode-go/gemini-4-hydrogen:medium`. `inherit-parent` never changes.
If the result is not the same model at a level it accepts, use the nearest level it does accept at
or below the target, or mark the role as needing a choice.

**(c) Show the roles and confirm.** Show every role with its model, marking any reference whose
model is not in the detected set as needing a choice. Also list each line step 2 dropped. Ask
whether to accept as-is or change specific roles, offering the detected models at their top level
plus `inherit-parent` as the options. Prefer `ask_user_question` over free text. For panel roles
(arena runners, interrogate reviewers) the value is a list, and one subagent runs per entry, alias
entries included, so the list length sets the count. `arena cross-judge pool` is also a list, but
Arena runs one judge. It tries only values from a family other than the parent's, in list order, so
order it by preference. An `inherit-parent` value never judges. `swarm workers` is the default
model for every worker unless a race or comparison assigns another model per arm.

### 4. Validate

Every model in the file must appear in `pi --list-models`, and every level must be one that model's
`thinkingLevelMap` accepts. `inherit-parent` always passes. If a chosen reference is not available,
stop and ask again.

### 5. Write the table

Write `~/.pi/agent/pstack-models.md` with a `# defaults: 3` line, a `# budget` line with the chosen
label and the level that label names, and one line per role, using the same labels poteto-mode uses.
Overwrite the whole file so re-runs stay idempotent. Shape:

```
# pstack model configuration. One line per role. Delete a line to fall back to the skill default.
# `inherit-parent` as a value: the role runs on the parent chat model (omit the subagent `model`).
# A panel list still counts every entry toward its fan-out.
# defaults: 3
# budget: large (max)
feature, refactoring: magpie/opencode-go/deepseek-v4-pro:max
bug-fix: magpie/opencode-go/deepseek-v4-pro:max
perf-issue: magpie/opencode-go/deepseek-v4-pro:max
hillclimb: magpie/opencode-go/deepseek-v4-pro:max
judgment and prose: magpie/opencode-go/gpt-6-luna:xhigh
arena runners: magpie/opencode-go/gpt-6-luna:xhigh, magpie/opencode-go/grok-4.7:xhigh, magpie/opencode-go/gemini-4-hydrogen:xhigh
arena cross-judge pool: magpie/opencode-go/grok-4.7:xhigh, magpie/opencode-go/gemini-4-hydrogen:xhigh
swarm workers: magpie/opencode-go/deepseek-v4-pro:high
interrogate reviewers: magpie/opencode-go/gpt-6-luna:xhigh, magpie/opencode-go/grok-4.7:xhigh, magpie/opencode-go/gemini-4-hydrogen:xhigh
```

Nothing loads this file automatically. The pstack skills read it when a step needs a model.

### 6. Confirm

Tell the user the table was written and that it applies to new sessions. Re-running this skill
updates it.

### 7. Offer a verification skill (optional)

Check whether the project has a way to drive the real app for proof (a `verify-*` skill, or an
existing harness). If not, offer once: "want a project-local verification skill, so agents can drive
the app the way a user does and prove changes work? I can generate one with
`/skill:create-verification-skill`." On yes, invoke it. On no, move on without pushing.

### 8. Offer a formal verification skill (optional)

Check whether the project already has a formal verification skill (a project skill that runs a model
checker, a proof, or another verifier against the code). If not, offer once: "want a formal
verification skill, so agents can prove a key property of your code holds in every case in scope,
not only the cases tests reach? I can generate one with `/skill:create-formal-verification-skill`."
On yes, invoke it. On no, move on without pushing.
"""

# ---------------------------------------------------------------- agent 定义

AGENT_RULES = {
    "poteto-agent.md": [
        (
            r"is_background: true\nmodel: claude-opus-5-5-xhigh-fast\n",
            "system-prompt: append\nauto-exit: true\n"
            "subagent_agents: worker, scout, verifier, researcher, poteto-agent, comment-sicko\n"
            "model: magpie/opencode-go/deepseek-v4-pro:max\n",
        ),
                (
            r"Substituting `generalPurpose` skips that read and drifts\.",
            "Substituting a general-purpose agent skips that read and drifts.",
        ),
        (
            r"With no path, before any other work, search "
            r"`~/\.pi/agent/extensions/pi-pstack/pstack/` for a file whose path ends in "
            r"`skills/poteto-mode/SKILL\.md`\. If more than one file matches, use the copy whose "
            r"`pstack/upstream\.json` has the highest `version`\.",
            "With no path, use `~/.pi/agent/extensions/pi-pstack/pstack/skills/poteto-mode/SKILL.md`.",
        ),
    ],
    "comment-sicko.md": [
        (
            r"^---\nname: comment-sicko\ndescription: A deranged comment-hater that savors deletion and "
            r"condemns workaround code\.\n---\n",
            "---\nname: comment-sicko\ndescription: A deranged comment-hater that savors deletion and "
            "condemns workaround code.\ntools: read, grep, find, bash\nsystem-prompt: append\n"
            "auto-exit: true\nmodel: magpie/opencode-go/deepseek-v4-pro:high\n---\n",
        ),
        (r"run `/skill:why` from the \*\*why\*\* skill", "run the **why** skill"),
    ],
}


def die(message: str) -> None:
    print(f"FAIL {message}", file=sys.stderr)
    sys.exit(1)


def fetch_upstream() -> Path:
    url = f"{REPO}/archive/{REF}.tar.gz"
    print(f"downloading {url}")
    with urllib.request.urlopen(url) as response:
        payload = response.read()
    root = Path(tempfile.mkdtemp(prefix="pstack-upstream-"))
    with tarfile.open(fileobj=io.BytesIO(payload), mode="r:gz") as archive:
        archive.extractall(root, filter="data")
    (checkout,) = list(root.glob("plugins-*"))
    return checkout / "pstack"


def sub(text: str, pattern: str, replacement: str) -> str:
    return re.sub(pattern, lambda _m: replacement, text)


def skill_command_rules(skills: list[str]) -> list[tuple[str, str]]:
    """`/name` → `/skill:name`，只匹配真实存在的技能目录名。

    反引号里的形式（表格、正文里的调用）与裸形式（frontmatter 描述、说明文字）都要改。
    """
    names = "|".join(sorted((re.escape(name) for name in skills), key=len, reverse=True))
    return [
        (rf"`/({names})`", "`/skill:\\1`"),
        (rf"(?<![\w`/.])/({names})\b", "/skill:\\1"),
    ]


MISSES: list[str] = []
GLOBAL_HITS: dict[str, int] = {}


def transform(text: str, rel: str, skills: list[str]) -> str:
    for pattern, replacement in GLOBAL_RULES:
        text, hits = re.subn(pattern, lambda _m: replacement, text)
        GLOBAL_HITS[pattern] = GLOBAL_HITS.get(pattern, 0) + hits
    for pattern, replacement in skill_command_rules(skills):
        text = re.sub(pattern, replacement, text)
    for pattern, replacement in FILE_RULES.get(rel, []):
        if not re.search(pattern, text):
            MISSES.append(f"{rel}: 逐文件规则没有匹配（{pattern[:70]}）")
        text = sub(text, pattern, replacement)
    if rel.startswith("agents/"):
        for pattern, replacement in AGENT_RULES[Path(rel).name]:
            if not re.search(pattern, text, re.MULTILINE):
                MISSES.append(f"{rel}: agent 规则没有匹配（{pattern[:70]}）")
        for pattern, replacement in AGENT_RULES[Path(rel).name]:
            text = sub(text, pattern, replacement)
    if rel == "skills/setup-pstack/SKILL.md":
        head, sep, body = text.partition("# Setup pstack")
        if not sep:
            MISSES.append("skills/setup-pstack/SKILL.md: 找不到 `# Setup pstack`")
        text = head + "# Setup pstack\n\n" + SETUP_PSTACK_BODY
    return text


def collect(upstream: Path) -> dict[str, tuple[bytes, int]]:
    files: dict[str, tuple[bytes, int]] = {}
    for entry in INCLUDE:
        path = upstream / entry
        if path.is_file():
            files[entry] = (path.read_bytes(), path.stat().st_mode & 0o777)
            continue
        for child in sorted(path.rglob("*")):
            if not child.is_file():
                continue
            rel = child.relative_to(upstream).as_posix()
            if any(rel == skip or rel.startswith(f"{skip}/") for skip in EXCLUDE):
                continue
            files[RENAME.get(rel, rel)] = (child.read_bytes(), child.stat().st_mode & 0o777)
    return files


def check_survivors(files: dict[str, tuple[bytes, int]]) -> list[str]:
    found: list[str] = []
    for rel, (payload, _mode) in files.items():
        if not rel.endswith(".md"):
            continue
        text = payload.decode("utf-8")
        for pattern, why in SURVIVORS:
            match = re.search(pattern, text)
            if match:
                line = text[: match.start()].count("\n") + 1
                # 上游自己的名字不算残留：These are pstack's own terms.
                found.append(f"{rel}:{line}: 改写后仍残留{why}（{match.group(0)!r}）")
    return found


def manifest() -> bytes:
    data = {
        "name": "pstack",
        "version": VERSION,
        "upstream": f"{REPO}/tree/main/pstack",
        "ref": REF,
        "generated_by": "programs/dev/pi/extensions/pi-pstack/scripts/vendor.py",
        "excluded": sorted(EXCLUDE) + ["automations/", "assets/", "docs/", "plugin.json"],
    }
    return (json.dumps(data, indent=2, ensure_ascii=False) + "\n").encode("utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--upstream", type=Path, help="本地 cursor/plugins 检出，默认从 GitHub 拉取")
    parser.add_argument("--check", action="store_true", help="只比对 pstack/ 是否与生成结果一致")
    args = parser.parse_args()

    upstream = args.upstream or fetch_upstream()
    if not (upstream / "skills").is_dir():
        die(f"{upstream} 不像 cursor/plugins 的 pstack 目录")

    collected = collect(upstream)
    skills = sorted(
        Path(rel).parent.name for rel in collected if rel.endswith("/SKILL.md")
    )
    files = {
        rel: (
            transform(payload.decode("utf-8"), rel, skills).encode("utf-8"),
            mode,
        )
        if rel.endswith(".md")
        else (payload, mode)
        for rel, (payload, mode) in collected.items()
    }
    for rel in FILE_RULES:
        if rel not in files:
            MISSES.append(f"{rel}: 改写表里有它，但上游树里没有这个文件")
    for pattern, _replacement in GLOBAL_RULES:
        if GLOBAL_HITS.get(pattern, 0) == 0:
            MISSES.append(f"全局规则没有匹配任何文件（{pattern[:70]}）")
    files["upstream.json"] = (manifest(), 0o644)
    leftovers = check_survivors(files)
    if MISSES and not args.check:
        print("上游措辞变了，这些规则要跟着改：", file=sys.stderr)
        for miss in MISSES:
            print(f"  {miss}", file=sys.stderr)
        return 1
    if leftovers:
        print("改完还有 Cursor 名词没清掉：", file=sys.stderr)
        for miss in leftovers:
            print(f"  {miss}", file=sys.stderr)
        return 1

    if args.check:
        on_disk = {p.relative_to(OUT).as_posix(): p for p in OUT.rglob("*") if p.is_file()} if OUT.is_dir() else {}
        drift = [
            rel
            for rel in sorted(set(files) | set(on_disk))
            if files.get(rel)
            != (
                (on_disk[rel].read_bytes(), on_disk[rel].stat().st_mode & 0o777)
                if rel in on_disk
                else None
            )
        ]
        if drift:
            print("pstack/ is out of date. Run `python3 scripts/vendor.py` and commit the result.")
            for rel in drift[:20]:
                print(f"  {rel}")
            return 1
        print(f"pstack/ is up to date ({len(files)} files).")
        return 0

    if OUT.exists():
        shutil.rmtree(OUT)
    executable = 0
    for rel, (payload, mode) in files.items():
        target = OUT / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payload)
        target.chmod(mode)
        if mode & 0o100:
            executable += 1
    print(f"{len(files)} files, {len(skills)} skills, {executable} executable")
    return 0


if __name__ == "__main__":
    sys.exit(main())
