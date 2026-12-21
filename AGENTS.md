# AGENTS.md

Operating notes for coding agents working in this repository.

## Build and check

```bash
nix build .#<host>                       # build a host without activating
nixos-rebuild build --flake .#<host>     # NixOS host
nix build .#darwinConfigurations.<host>.system   # nix-darwin host
nix fmt                                  # format every .nix file
nix flake check --print-build-logs       # lint + eval checks
nix-fast-build --flake .#cacheable.<system>  # build everything CI caches for one system
just lint-skills                         # pi-pstack skill tree lint
```

The dev environment is `devenv.nix` (enter with `devenv shell`). Do not add a
`devShells` output to `flake.nix`. An attr of `cacheable.<system>` is a plain
attribute set (`nix-fast-build` target) holding every host closure, custom package,
check and formatter for that system.

`just table` prints what each host derives (`docker`, `easytier`, `mihomo`, `nvidia`, `sshd`);
`just programs` prints the Home Manager program modules each host enables.

## Layout

Composition uses standard Nix module `imports` and `options`/`config` merging —
no custom dispatcher or external structural linter.

| Path | Role |
|---|---|
| `pkgs/` | All custom package definitions (`pkgs/<name>/package.nix`, plus `pkgs/nixpaks/` for QQ/WeChat). Auto-exposed as `.#<name>` and derived into `packageMatrix` for `update-pkgs.yml`. |
| `modules/shared/` | Cross-platform shared Nix logic (`easytier.nix`, `easytier-peers.nix`, `mihomo/config.yaml`, `darwin-daemon.nix`). |
| `modules/system/` | OS-specific and cross-layer system modules (NixOS / nix-darwin). Cross-layer capabilities (`easytier`, `mihomo`, `android-tools`) also contribute user-side config via `home-manager.sharedModules`. |
| `modules/home/` | Cross-platform Home Manager modules that carry real configuration or state (`fish`, `git`, `gnupg`, `kitty`, `nixvim`, `pi`, `ssh`, `yazi`, `zellij`, `zen-browser`, etc.). |
| `profiles/base/` | Runtime baselines: `nixos.nix`, `darwin.nix`, `wsl.nix` (inherits `nixos.nix`), and `home-manager.nix`. |
| `profiles/home/` | Reusable user role bundles: `cli.nix` (shared by all dev hosts; zero-config CLI tools live here as grouped package lists) and `gui.nix` (cross-platform GUI workstation apps). |
| `profiles/desktop-wayland/` | Complete Linux Wayland desktop bundle (NixOS + Home Manager). |
| `profiles/server.nix` | Server infrastructure base (`nginx`/ACME, PostgreSQL, `fail2ban`, firewall, `backup`, `notify`). |
| `hosts/<hostname>/` | Single source of truth for each machine: `default.nix` (profiles, extra modules, hardware/boot/sops wiring, per-host overrides) plus optional `hardware.nix`. |
| `lib/` | Minimal helpers (`scanPaths`, `mime-defaults`, `nix-settings`, `mkUpdateScript`). |
| `vars/` | Shared identity only (`git`, `ssh`). |
| `secrets/` | sops-nix encrypted secrets (see `docs/secrets.md`). |
| `scripts/` | `lint-skills.py` and `update-flake.sh`. |

## Rules for changes

- **Packages vs. Modules vs. Package Lists**:
  - Custom derivations go in `pkgs/<name>/package.nix` and must declare `passthru.updateScript` or `passthru.noUpstream = true` (`checks.update-scripts` enforces this).
  - Zero-config CLI/GUI tools belong in the grouped `home.packages` lists in `profiles/home/{cli,gui}.nix` (or the host's `default.nix`), not in standalone single-file module directories.
  - Only programs/services with real configuration, state, or wiring get a module in `modules/{home,system}/`.
- **Inversion of Control**: Infrastructure bases (`backup`, `notify`) expose mergeable `my.*` options (`my.backup.paths`, `my.notify.gotifyUrl`); service modules register themselves instead of the base hardcoding service names or paths.
- **Cross-layer cohesion**: When a system capability also implies user-side config (e.g. `easytier` SSH aliases, `mihomo` CLI, `android-tools`), emit the user piece via `home-manager.sharedModules` from the system module (inert when `home-manager.users` is empty).
- **Platform checks**: Use `pkgs.stdenv.hostPlatform.{isLinux,isDarwin}` and `osConfig.wsl.enable or false`.
- **Adding a host**: Create `hosts/<hostname>/default.nix` (and `hardware.nix` if NixOS) and register it in `hostDefs` in `flake.nix`.
- **pi-pstack**: Edit `modules/home/pi/extensions/pi-pstack/scripts/vendor.py` and run `just vendor-pstack` instead of hand-editing `pstack/`.

## Style

- `alejandra` formatting, `deadnix` and `statix` clean. CI runs all three.
- Match the existing comment style; Chinese comments are fine and common.
- Secrets only through `sops-nix` and `secrets/*.yaml`. Never commit plaintext tokens, keys or passwords.
