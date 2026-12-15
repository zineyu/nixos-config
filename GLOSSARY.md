# Context and Glossary

This repository builds complete NixOS and nix-darwin systems for personal
machines, using a single flake that combines system-level modules with
user-level Home Manager modules. Composition is **import-as-enable**: a host
runs exactly the units and subsystems its own directory lists, plus the baseline
every host of its platform gets. A Unit lives in `units/`; a host-level bundle
lives in `env/`.

The canonical language of this repository is the term list below. Every term
used in `AGENTS.md`, `README.md`, and the pi skills follows
this list. Use the term as written here, and avoid the words listed under
`_Avoid_`.

## Language

**Import-as-Enable**:
The composition model. `lib/mkSystem.nix` gives every system three inputs: the
platform's Base Layer, the Env Subsystems named in `hosts/<hostname>/envs.nix`, and
the Units named in `hosts/<hostname>/units.nix`. A name resolves to the layer files
that exist for that platform (`user.nix`, `system.nix`, `darwin.nix`). Nothing is
discovered by scanning the tree, so listing is the only way to turn something on,
and `scripts/lint-structure.py` R5 fails when a listed name does not exist or a
module nobody lists goes stale.
_Avoid_: broadcast-and-gate, opt-in tree, feature flag, plugin architecture.

**Host Inventory**:
The structured mapping in `inventory.nix` (repo root) from hostname to machine
metadata: `system`, `platform`, `form`, `profile`, `facts` (required), `userEnvironment`,
optional `homeStateVersion`. It describes what a machine *is*; it does
not select software. `flake.nix` consumes it to build one system per host (WSL uses the
NixOS build path) and derive the CI matrix.
_Avoid_: host registry, hosts file, list.

**Host Metadata**:
The typed projection of a Host Inventory entry, delivered to every module as the `host`
specialArg: `host.platform`, `host.form` and `host.profile` (each an Axis with a `name`
and one boolean per vocabulary value), and `host.facts`, the machine's hardware Fact
sheet. Modules read it for content that differs by platform or hardware, never to decide
whether they exist.
_Avoid_: host config, host vars, machine profile.

**Axis**:
One of `platform` (`nixos` / `wsl` / `darwin`), `form` (`vm` / `pc` / `server`) or
`profile` (`work` / `personal`). The vocabulary lives in `lib/host-axes.nix`; each axis
projects to `{ name = "<value>"; <value> = <bool>; }`, total over its vocabulary, so a module
writes `host.platform.wsl` rather than comparing strings. `platform.linux` is a convenience
predicate for `nixos` or `wsl`. Axes are declared top-level in the Host Inventory and
describe the machine; they do not enable software.
_Avoid_: kind, host type, dimension.

**Fact**:
A machine value that comes from the world instead of from a preference, stored in the Host
Inventory's `facts`: `facts.gpu` (vendors, PRIME bus ids). Facts are
required and typed — a missing fact is an evaluation error, never a default. A unit reads
facts for the values it cannot derive (bus ids, driver choice); it is listed by the host
like any other unit.
_Avoid_: host data, hardware vars, properties, attributes.

**Host**:
A single machine configuration, represented by `hosts/<hostname>/`: `units.nix` (what it
runs), optional `envs.nix` (which subsystems it opts into), `system.nix` (system facts),
optional `hardware.nix` produced by the platform installer, and optional `knobs.nix` for
Home Manager option overrides. It carries no labels, because software selection is the file
itself.
_Avoid_: machine, device, node.

**Home Manager Configuration**:
The Home Manager configuration of the single user `zine`. `lib/mkSystem.nix` wires the
Base Layer, the `home` layer of every listed subsystem and every listed unit's `user.nix`
into `home-manager.users.zine` for every host whose Host Inventory entry sets
`userEnvironment = true`, importing that host's `hosts/<hostname>/knobs.nix` when it
exists. Absence of the Home Manager Configuration is declared in metadata; absence of
`knobs.nix` means "no per-host option overrides on this host".
_Avoid_: user entry, profile, `users/<username>/`, User Environment.

**Host Overrides (`knobs.nix`)**:
`hosts/<hostname>/knobs.nix`. It assigns `zine.*` module options only — a font size, a
layout choice — because those are the differences that can be neither derived nor shared.
Whether a unit belongs to a host follows from `units.nix`; hardware differences live in
Facts. The file is optional: hosts without a per-host option override have none.
What makes the Home Manager Configuration exist is `userEnvironment = true`, not the file's
presence.
_Avoid_: host file, organization file, home module, switch table, Machine File.

**Module Option (`zine.*`)**:
A typed option declared via `lib.mkOption` by the module that owns the setting, always
with a default — `zine.programs.kitty.fontSize`, `zine.<area>.<name>`. It is the only
place a *degree* difference between devices may live: `hosts/<hostname>/knobs.nix`
assigns `zine.*` options, and nothing else. Adding a new option is justified only once a
second device needs a different value.
_Avoid_: parameter, override, tweak, setting, knob.

**Unit**:
A self-contained directory `units/<name>/`, one per concept, whatever layers that concept
touches. The filenames say where each part is evaluated: `user.nix` (Home Manager),
`system.nix` (NixOS), `darwin.nix` (nix-darwin), `package.nix` (Package Definition). A unit that
exists on two platforms has two system files in the same directory; one that spans both
layers has `user.nix` beside `system.nix`. A unit exists on a host only when that host's
`units.nix` names it, and the file bodies are unconditional: the list is the switch.
Native configuration files live in the same directory.
_Avoid_: program module, package config, app config, entry.

**Env Subsystem**:
A host-level bundle under `env/<name>/{system,home}/default.nix`, imported only by hosts
that name it in `envs.nix`. Its leaves share options and cannot be enabled one by one
(`desktop`, `server`, `wsl`), so the unit of choice is the bundle. A capability that fits in
one file and needs nothing from siblings is a Unit, not a subsystem.
_Avoid_: DE, platform config, host layer, module tree.

**Base Layer**:
`env/base/`, the ungated baseline per module system: `nixos/` (docker, i18n, nix, nix-index,
packages, users), `home/` (the state version, `programs.home-manager.enable`), `darwin/` (nix,
nix-index, sops, users). `lib/mkSystem.nix` adds `env/base/home` to every Home Manager Configuration and
`env/base/nixos` / `env/base/darwin` to every system. It is the one thing a host never lists.
_Avoid_: common home, shared user layer, `modules/home`.

**Desktop subsystem**:
The desktop, one directory with two halves: `env/desktop/home/` is the user-level Wayland
desktop (Umbriel compositor config, Noctalia shell config, fonts, icon theme, XDG user
dirs) and `env/desktop/system/` is the matching NixOS configuration (Noctalia Greeter on
greetd, Umbriel session, portal, audio, bluetooth, graphics, input method, stylix).
A host opts in by naming `"desktop"` in its `envs.nix`; the system half pulls in third-party
modules that cannot deactivate themselves, which is why the bundle is all-or-nothing.
_Avoid_: DE, WM config, desktop stack.

**Package Definition**:
`units/<name>/package.nix`, called by path from the module that installs the package. The
flake exposes it as `.#<name>` (attribute = directory name), which is also the name
`nix-update --flake <name>` uses; a self-maintained `update.sh` sits beside it. A package
definition with no upstream to follow declares `passthru.noUpstream = true` instead of
carrying an `updateScript`.
_Avoid_: package recipe, pkgs entry, derivation file.

**Skill Tree**:
`units/pi/extensions/pi-pstack/pstack/skills/<name>/SKILL.md`, generated by
`units/pi/extensions/pi-pstack/scripts/vendor.py` from upstream pstack and
registered with pi by the extension itself, so
nothing is linked into `~/.agents/skills/`. This repository ships no hand-written skills and
no pi prompt templates; if you add one, pi reads it from `~/.pi/agent/prompts/` and the
repository does not manage it.
_Avoid_: command, skill catalog, prompt template.

## Example dialogue

> **Explorer**: I want to add a new keyboard daemon for the desktop host. Where
> does it go?
>
> **Maintainer**: Create `units/<name>/system.nix` and add the name to
> `hosts/tianxuan/units.nix`. If it only makes sense together with the desktop's other
> pieces, it belongs inside `env/desktop/system/` instead. Either way there is no switch
> to set: the list is the switch, and `lib/mkSystem.nix` resolves the name to the file.
>
> **Explorer**: The kitty font is too big on this machine. Where do I change it?
>
> **Maintainer**: In `hosts/<hostname>/knobs.nix`, one line:
> `zine.programs.kitty.fontSize = 12.0;`. The `zine.*` module option, its type
> and its default live in `units/kitty/user.nix`; `knobs.nix` only assigns it. Degree
> differences never reach into upstream option paths, and `scripts/lint-structure.py` rejects
> them if they do.
>
> **Explorer**: Where does a user-level systemd timer go?
>
> **Maintainer**: `env/base/home/`, which every Home Manager Configuration already gets. If only some
> hosts need it, it is a Unit instead, and those hosts list it.
>
> **Explorer**: How do I turn Docker off on one host?
>
> **Maintainer**: You cannot — `virtualisation.docker` is part of the NixOS baseline, because
> every host needs it. A per-host exception would be a new baseline split, not a switch.
>
> **Explorer**: Two hosts list the same unit. Do they share its config?
>
> **Maintainer**: The unit file is shared; the assignment is not. Anything that differs per
> host is either a Fact (hardware), a `zine.*` Module Option assigned in `knobs.nix` (degree), or the
> module's own reading of `host.platform` (content). If two hosts need genuinely different
> content with no shared truth, they need two units.
>
> **Explorer**: What happens if I list a name that does not exist?
>
> **Maintainer**: The commit fails. `scripts/lint-structure.py` R5 checks both directions:
> every name in a `units.nix` or `envs.nix` must resolve, and every unit with module files
> must be listed by at least one host.
>
> **Explorer**: Why are there two files per machine, and why is one usually missing?
>
> **Maintainer**: They are two module namespaces, not two copies of anything.
> `hosts/<hostname>/system.nix` is NixOS or nix-darwin and holds the machine's boot and
> hardware wiring; `hosts/<hostname>/knobs.nix` is Home Manager and holds only `zine.*`
> knob overrides — usually nothing, because most hosts have no degree difference. Software
> selection is `units.nix`, and `userEnvironment = true` decides whether a Home Manager Configuration
> exists at all.

## Composition map

```mermaid
graph TD
    Inv["inventory.nix<br/>platform + form + profile<br/>facts + userEnvironment"] --> Mk["lib/mkSystem.nix<br/>specialArgs.host<br/>axes + facts"]
    Host["hosts/&lt;host&gt;/<br/>units.nix + envs.nix"] --> Mk
    Mk --> Base["env/base/{nixos,darwin}: always"]
    Mk --> Envs["env/&lt;name&gt;/{system,home}<br/>named in envs.nix"]
    Mk --> Units["units/&lt;name&gt;/{system,darwin,user}.nix<br/>named in units.nix"]
    Mk --> HostFiles["hosts/&lt;host&gt;/<br/>system.nix + hardware.nix + knobs.nix"]
```
