# pstack in pi

This file is the adapter for the pi port. The generated `pstack/` tree already spells pi's names in
most places; read this file when you meet a Cursor name in the text, when a step asks for a Cursor
feature, or when you need to know where pstack itself lives.

## Where things are

| What | Where |
|---|---|
| This tree | `~/.pi/agent/extensions/pi-pstack/pstack/` (read-only, Nix store) |
| Skills | `~/.pi/agent/extensions/pi-pstack/pstack/skills/<name>/SKILL.md`, loaded by the extension |
| Agents | `poteto-agent` and `comment-sicko`, from `~/.pi/agent/agents/` |
| Per-role models | `~/.pi/agent/pstack-models.md`, written by `/skill:setup-pstack` |
| This workspace's transcripts | `~/.pi/agent/sessions/--<cwd with every / and : turned into ->--/` |

## Tools

| Cursor name in the text | pi |
|---|---|
| `subagent` (was `Task`) | the `subagent` tool: `{ agent, task, model?, cwd?, name? }` |
| `agent: "poteto-agent"` (was `subagent_type`) | a profile from `~/.pi/agent/agents/`; `scout` is read-only, `worker` writes, `verifier` verifies a spec |
| `ask_user_question` (was `AskQuestion`) | the `ask_user_question` tool; one question, options optional |
| `todo` tool | `add` one entry at a time, `toggle` by id, `list` to review |
| `/skill:<name>` | a skill command; `disable-model-invocation: true` skills only run this way |
| A shell loop over `pi --continue --print` | replaces Cursor's `/loop`: `until <predicate>; do pi --continue --print '<goal>. done means <predicate>.'; done` |
| `cwd` pointing at a git worktree | replaces a Cursor cloud agent; create it with `git worktree add` |
| the review bot | any CI review bot on the PR; triage threads in `skills/poteto-mode/references/review-bot-triage.md` |

Subagents run detached and deliver their result back as a steer message, so no call needs a
background flag. Resume one with `subagent_message`. A finished subagent stays resumable under the
same name.

## Models

Per-role models live in `~/.pi/agent/pstack-models.md`, one `role: <provider>/<model>:<thinking>`
line each. The `:<thinking>` suffix is the level, on the ladder `max` > `xhigh` > `high` > `medium`
> `low`, clamped to what the model supports. `inherit-parent` means the role runs on the parent
chat's model. Nothing loads the file automatically; read it when a step asks for a role.

A model's family is its last path segment up to the first hyphen: `magpie/opencode-go/gemini-4-hydrogen:xhigh`
is `gemini`. Panels avoid one family for the judge.

## Cursor-only steps

pi has no Cursor Automations, no Bugbot of its own, no cloud agents, no Custom Modes, and no
built-in plan mode. When a step needs one, put one line in your reply, `Skipped in pi: <step>.
<reason>.`, then continue with the next step. Do not stop, ask, or retry. When a later step needs
what the skipped one made, such as a URL or a key, leave a placeholder and name it in the line.
