---
name: setup-pstack
description: Configure which models pstack uses per role and at what reasoning budget. Detects your available models and writes the role table that overrides the skill defaults. Use when the user asks for /skill:setup-pstack, "configure pstack models", "pstack budget", or changing pstack's model choices.
---

# Setup pstack

## Steps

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
