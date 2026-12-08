# AGENTS.md

Operating notes for coding agents working in this repository. Read
`GLOSSARY.md` (project context, example dialogue and the canonical terms — Host,
Unit, Env Subsystem, Package Recipe, Machine File, Host Inventory, User
Environment) before changing structure.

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
changing a machine file instead of evaluating hosts one option at a time.

## Layout

Two business trees answer the two questions a reader has. `units/` holds one
concept per directory and answers "where does this program live"; `env/` holds
the baseline plus the subsystems a host opts into. Which of them a host gets is
written in that host's own directory, never inferred from metadata.

| Path | Role |
|---|---|
| `inventory.nix` | Host Inventory: `system`, `platform` (nixos/wsl/darwin), `form` (vm/pc/server), `profile` (work/personal), `facts` (required: `gpu`), `userEnvironment`, optional `homeStateVersion`, optional `deploy`. Metadata only; it no longer selects software. |
| `hosts/<hostname>/units.nix` | The units this host runs, by name. Listed = enabled. |
| `hosts/<hostname>/envs.nix` | Optional: the subsystems this host opts into (`desktop`, `server`, `wsl`). Absent means none. |
| `hosts/<hostname>/system.nix` | Machine facts only: boot loader, kernel, timezone, secret wiring. Imports `hardware.nix` when the platform generated one; never module trees. |
| `hosts/<hostname>/hardware.nix` | Optional: the `nixos-generate-config` output. Present only where the platform produces one. |
| `hosts/<hostname>/knobs.nix` | Optional Machine File: `zine.*` knob assignments only. Most hosts have none. |
| `env/base/{nixos,home,darwin}/` | The broadcast baseline per module system: NixOS baseline, Home Manager baseline (state version), Darwin baseline. Every host of that platform gets it. |
| `env/<name>/{system,home}/default.nix` | An Env Subsystem: a host-level bundle whose leaves share options (`desktop`, `server`, `wsl`). Opt-in through `hosts/<hostname>/envs.nix`. |
| `units/<name>/` | One concept, one directory. Files name the layer: `user.nix` (Home Manager), `system.nix` (NixOS), `darwin.nix` (nix-darwin), `package.nix` (Package Recipe). Native config files sit beside them. |
| `units/pi/extensions/` | pi extensions, linked per directory into `~/.pi/agent/extensions/`. `pi-pstack` is the exception with generated content: edit `units/pi/extensions/pi-pstack/scripts/vendor.py` and re-run it instead of touching `pstack/`, which is upstream's tree with the pi names translated. |
| `overlays/` | Overlay functions: `nixpaks.nix` (the `pkgs.nixpaks.*` overlay) plus its manifests in `nixpaks/` (`common.nix`, `qq.nix`, `wechat.nix`). |
| `lib/` | Generic helpers (`mkSystem`, `scanPaths`, `units.nix`, `nix-settings`, `host-axes`, `mkUpdateScript`, `mime-defaults`). |
| `vars/` | Shared identity only (`git`, `ssh`). Machine facts belong to the Host Inventory's `facts`. |
| `secrets/` | sops-nix encrypted secrets (see `docs/secrets.md`). |
| `scripts/` | Linters that enforce structure: `lint-skills.py`, `lint-structure.py` (AST-based) plus its self-test `test-lint-structure.py`; `update-flake.sh` is the `just update` body. |

Composition is **import-as-enable**. `lib/mkSystem.nix` wires three things into
every system: the platform's `env/base` baseline, the subsystems named in
`hosts/<hostname>/envs.nix`, and the units named in `hosts/<hostname>/units.nix`,
each resolved to the layer file that exists (`user.nix`, `system.nix`,
`darwin.nix`). Nothing is discovered by scanning, so a unit or subsystem that no
host lists is inert, and `scripts/lint-structure.py` R5 fails on it.

`platform`, `form` and `profile` stay in the inventory as machine metadata and
feed hardware facts and CI matrices; they no longer enable software.

`scripts/lint-structure.py` enforces the rules (R1–R5, `just lint-structure`).
Inventory completeness is not a lint rule: `mkHost` in `lib/mkSystem.nix` throws on a
missing `platform` / `form` / `profile` / `facts.gpu`, and
`checks.x86_64-linux.host-metadata` forces that evaluation in CI.

## Rules for changes

- **New unit**: create `units/<name>/` with the layer files it needs — `user.nix` for
  Home Manager software, `system.nix` for NixOS, `darwin.nix` for nix-darwin — and list
  the name in the `units.nix` of every host that should run it. No host metadata, no
  gate, no scan: if a host does not list the name, the unit does not exist there.
- **Grouped unit**: one `user.nix` may install several packages at once when they
  share one purpose and one gate, e.g. `units/text-tools/user.nix`. The unit is the
  reason the packages are installed together, not the package. A single package that
  needs its own config or knob keeps its own directory.
- **New device difference**: a value with a default becomes a `zine.*` knob with a
  default in the module that owns it, assigned from `hosts/<hostname>/knobs.nix`.
  Hardware differences live in `facts`, not in knobs. Never branch on `host.name`.
- **New package recipe**: create `units/<name>/package.nix` and call it by path from
  the module that installs it (`./package.nix` from the same unit,
  `../<other>/package.nix` from a sibling); the flake exposes it as `.#<name>`
  (attr = directory name) for `nix build` and `nix-update`. A self-maintained
  `update.sh` sits beside it. Every recipe carries `passthru.updateScript`, or
  `passthru.noUpstream = true` when it has no upstream to follow: the
  `update-pkgs.yml` package list is derived from the flake
  (`checks.update-scripts`), so a recipe with neither fails a check instead of
  quietly stopping its updates. A recipe that only builds on some systems
  declares that in `meta.platforms`: the flake's `packages` output drops it
  everywhere else, and `update-pkgs.yml` runs one leg per system.
- **New host**: add an entry to `inventory.nix` with `platform`, `form`,
  `profile` and `facts` (`gpu` is required), then create
  `hosts/<hostname>/system.nix` with machine wiring only, plus `hardware.nix` when
  the installer generated one. Add `hosts/<hostname>/units.nix` with what it runs,
  `hosts/<hostname>/envs.nix` when it needs a subsystem, and `knobs.nix` only if it
  has a degree difference. Set `userEnvironment = true` when it needs a User
  Environment.
- **New Env Subsystem**: a bundle whose leaves share options (they cannot
  deactivate themselves one by one) goes in `env/<name>/{system,home}/default.nix`,
  and every host that wants it lists the name in `envs.nix`. A capability that fits
  in one file and needs nothing from siblings is a Unit. `env/base/` holds only what
  every host of a platform needs and is not listed anywhere.
- Keep native config files next to the module that installs them.

## Style

- `alejandra` formatting, `deadnix` and `statix` clean. CI runs all three.
- Match the existing comment style; Chinese comments are fine and common.
- Prefer editing the smallest surface; do not restructure unrelated trees.

## Security

- Secrets only through `sops-nix` and `secrets/*.yaml`. Never commit plaintext
  tokens, keys or passwords, and never place secrets in the Nix store.
- `{{NAME_…}}` placeholders are injected at runtime; use them verbatim.
