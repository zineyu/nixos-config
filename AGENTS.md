# AGENTS.md

Operating notes for coding agents working in this repository. Read
`GLOSSARY.md` (project context, example dialogue and the canonical terms — Host,
Tag, Gate, Program Module, Host Inventory, User Environment) before changing
structure.

## Build and check

```bash
nix build .#<host>                       # build a host without activating
nixos-rebuild build --flake .#<host>     # NixOS host
nix build .#darwinConfigurations.<host>.system   # nix-darwin host
nix fmt                                  # format every .nix file
nix flake check --print-build-logs       # lint + eval + deploy checks
nix-fast-build --flake .#cacheable.<system>  # build everything CI caches for one system
just lint-skills                         # pi-pstack skill tree lint
just deploy <host>                       # deploy-rs to a remote host
```

The dev environment is `devenv.nix` (enter with `devenv shell`). Do not add a
`devShells` output to `flake.nix`. An attr of `cacheable.<system>` is a plain
attribute set (it is a `nix-fast-build` target, not a single derivation): it
holds every host closure, custom package, check and the formatter for that
system, and `build.yml` builds it one leg per system so none of those outputs
only ever live on one machine. The same checks also run as git hooks (alejandra,
deadnix, statix, `scripts/lint-structure.py` with its self-test, `scripts/lint-skills.py`), so
structural violations fail at commit time instead of only in CI.

`just table` prints what each host derives (docker, tailscale, mihomo, nvidia, sshd);
`just programs` prints the Home Manager program modules each host enables. Run them after
changing a gate instead of evaluating hosts one option at a time.

## Layout

| Path | Role |
|---|---|
| `inventory.nix` | Host Inventory: the single source of host differences (`system`, `platform` (nixos/wsl/darwin), `form` (vm/pc/server), `profile` (work/personal), `facts` (required: `gpu`), `tags`, `userEnvironment`, optional `homeStateVersion`, optional `deploy`). |
| `hosts/<hostname>/default.nix` | Machine facts only: boot loader, kernel, timezone, secret wiring. Imports `hardware-configuration.nix`; never module trees. |
| `hosts/<hostname>/home.nix` | Optional Machine File: `zine.*` knob assignments only. Most hosts have none; `userEnvironment = true` decides whether a User Environment exists. |
| `modules/nixos/` | NixOS system modules: `common/` (baseline), `hardware/` (`nvidia.nix`), `platform/` (`wsl.nix`, `wsl-config.nix`), `desktop/` (the system half of the desktop, on `host.hasTag "gui"`), `server/` (on `host.form.server`). |
| `modules/darwin/` | nix-darwin system modules: `nix.nix`, `nix-index.nix`, `sops.nix`, `kanata.nix`. |
| `modules/home-manager/` | Home Manager modules: `common/` (state version) and `desktop/` (the user half of the desktop, on `gui` + `platform.linux`). |
| `modules/shared/` | Cross-platform leaves: `sshd.nix`, `tailscale/{nixos,darwin}.nix`, `mihomo/{config.yaml,nixos,darwin}.nix`, `kanata/layers.kbd`. |
| `programs/<category>/<name>/` | One self-contained program: `default.nix` and native config files. Categories: `shell`, `terminal`, `dev`, `gui`, `misc`. |
| `programs/dev/pi/extensions/` | pi extensions, linked per directory into `~/.pi/agent/extensions/`. `pi-pstack` is the exception with generated content: edit `programs/dev/pi/extensions/pi-pstack/scripts/vendor.py` and re-run it instead of touching `pstack/`, which is upstream's tree with the pi names translated. |
| `pkgs/<name>/` | One custom package recipe: `package.nix` (attr `.#<name>`) plus an optional self-maintained `update.sh` beside it. The sole exception is the pi extension `pi-fff`, whose recipe shares its directory with the npm source tree it builds. |
| `overlays/` | Overlay functions: `nixpaks.nix` (the `pkgs.nixpaks.*` overlay) plus its manifests in `nixpaks/` (`common.nix`, `qq.nix`, `wechat.nix`). |
| `lib/` | Generic helpers (`mkSystem`, `scanPaths`, `nix-settings`, `host-axes`, `mkUpdateScript`). |
| `vars/` | Shared identity only (`git`, `ssh`). Machine facts belong to the Host Inventory's `facts`. |
| `secrets/` | sops-nix encrypted secrets (see `docs/secrets.md`). |
| `scripts/` | Linters that enforce structure: `lint-skills.py`, `lint-structure.py` (AST-based difference axes) plus its self-test `test-lint-structure.py`; `update-flake.sh` is the `just update` body. |

Composition is **broadcast-and-gate**: `lib/mkSystem.nix` imports
every module tree for its platform; each module gates itself on
`host.hasTag "<tag>"`, `host.platform.<platform>`, `host.form.<form>` or
`host.profile.<profile>` (or is ungated baseline). Hosts never carry import
lists or switch tables, and `imports` lists stay unconditional so
every host evaluates every module.

Differences use orthogonal axes: **platform** (nixos/wsl/
darwin), **form** (vm/pc/server), **profile** (work/personal) → inventory;
**facts** (hardware: GPU) → inventory's `facts`; **labels** (what the
machine *is*) → `tags`, read with `host.hasTag "<tag>"`; **degree** (a
value with a default) → a `zine.*` knob assigned by a Machine File.
`scripts/lint-structure.py` enforces the rules (R1–R5, `just lint-structure`).
Inventory completeness is not a lint rule: `mkHost` in `lib/mkSystem.nix` throws on a
missing `platform` / `form` / `profile` / `facts.gpu`, and
`checks.x86_64-linux.host-metadata` forces that evaluation in CI.

## Rules for changes

Before writing a gate or changing how a host differs, read the **Tag**, **Gate** and
**Axis** entries in the Language section of `GLOSSARY.md`: they define what each
metadata field means.

- **New program**: create `programs/<category>/<name>/default.nix` and test the
  prerequisite it needs — `lib.mkIf (host.hasTag "gui")`, `lib.mkIf host.form.pc`,
  `lib.mkIf host.platform.linux` — or write `config = { … };` if it belongs to
  the baseline. Do not register it in the inventory. A per-device parameter
  becomes a `zine.<program>.<name>` option **with a default** in that module;
  never a Machine File writing upstream option paths.
- **Pure package list**: a module may install several packages at once when they
  share one purpose and one gate, e.g. `programs/misc/text-tools/default.nix`.
  The unit is the reason the packages are installed together, not the package.
  A single package that needs its own config, knob or gate keeps its own
  directory; a bare `home.packages = [pkgs.x];` that stands alone may stay a
  directory too — this rule permits grouping, it does not require it.
- **New device difference**: decide the axis first.
  Platform/form/profile → their dedicated fields; a label → `tags`, tested with
  `host.hasTag "<tag>"`; hardware → `facts`; a value with a default → a
  knob overridden from `hosts/<hostname>/home.nix`. Never branch on `host.name`.
- **New custom package**: create `pkgs/<name>/package.nix` and call it by path
  from the module that installs it; the flake exposes it as `.#<name>` (attr =
  directory name) for `nix build` and `nix-update`. A self-maintained `update.sh`
  sits beside the recipe. Every recipe carries `passthru.updateScript`: the
  `update-pkgs.yml` package list is derived from the flake
  (`checks.update-scripts`), so a recipe without one fails a check instead of
  quietly stopping its updates. A recipe that only builds on some systems
  declares that in `meta.platforms`: the flake's `packages` output drops it
  everywhere else, and `update-pkgs.yml` runs one leg per system, so each recipe
  is updated on a runner whose system can build it. Only a
  recipe that builds its own source tree
  (`src = ./.`, e.g. `programs/dev/pi/extensions/pi-fff`) stays where that source
  lives and is exempt.
- **New host**: add an entry to `inventory.nix` with `platform`, `form`,
  `profile` and `facts` (`gpu` is required), then create
  `hosts/<hostname>/default.nix` with machine wiring only. Set
  `userEnvironment = true` when it needs a User Environment; add
  `hosts/<hostname>/home.nix` only if it also has a degree difference.
- **New Tag**: add the label to the host's `tags` list in
  `inventory.nix` and let the module test it with
  `lib.mkIf (host.hasTag "<tag>")`. A tag describes what the host *is*; it is
  not a switch — platform, form and profile are separate axes; GPU is a fact.
  There is no tag vocabulary file; the interface is checked from both ends
  instead: `scripts/lint-structure.py` R5 fails when a module reads a tag no host
  carries, and when a host carries a tag no module reads. Keep `imports`
  unconditional.
- **New system capability**: a module that only some hosts need goes in the tree
  its precondition names — `modules/shared/` when both platforms share it,
  `modules/nixos/` (or its `common/`, `hardware/`, `platform/`, `desktop/`,
  `server/` subtree) or `modules/darwin/` when one does — and tests that
  precondition in its body. `modules/nixos/common/` holds only what every NixOS
  host needs. The platform entry scans what it imports, so a new leaf is a bare
  `.nix` file and a new subsystem is a directory whose `default.nix` either scans
  its leaves or gates the whole subtree; neither needs an edit to the entry file.
- Keep native config files next to the module that installs them.

## Style

- `alejandra` formatting, `deadnix` and `statix` clean. CI runs all three.
- Match the existing comment style; Chinese comments are fine and common.
- Prefer editing the smallest surface; do not restructure unrelated trees.

## Security

- Secrets only through `sops-nix` and `secrets/*.yaml`. Never commit plaintext
  tokens, keys or passwords, and never place secrets in the Nix store.
- `{{NAME_…}}` placeholders are injected at runtime; use them verbatim.
