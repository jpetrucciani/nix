# hms and hmx

`mods/hms.nix` defines the repo's preferred rebuild helpers.

These are convenience wrappers for people already using this repo day to day. If you are only exploring, the plain `nix build .#...` commands in [Daily Workflows](/daily-workflows) are the simpler starting point.

## What Gets Exposed

- `hmx.<host>`, host-specific scripts with `build`, `diff`, and `switch` actions for both NixOS and nix-darwin
  machines.
- `hms`, a helper that pulls the repo and runs one of those actions for the current machine.

Calling either script without an action is equivalent to `switch`, so existing `hms` and direct `hmx.<host>` usage keeps
working.

## Behavioral Notes

- `hms` and `hmx.<host>` are `pog` scripts, so every action works either positionally (`build`, `diff`, `switch`) or as
  a flag (`--build`/`-b`, `--diff`/`-d`, `--switch`/`-s`), with shell completions and `--help`.
- `hms` expects the repo checkout at `~/cfg` and a `machine-name` command on `PATH` (installed by `home.nix`, or override
  with `--host`/`-H`). It builds the host's system output with `jix build` (pass `--use-nix` or `HMS_USE_NIX=1` to fall
  back to `nix build`). `hms switch` (the default action) pulls `origin main` before building unless `--no-pull` is
  passed; `hms build` and `hms diff` inspect the local checkout without pulling unless `--pull` is passed. `hmx.<host>`
  builds against `$HOME/cfg#<host>`.
- `build` (`--build`/`-b`) builds the system configuration and prints its store path without activating it.
- `diff` (`--diff`/`-d`) builds the system configuration, then uses `jix diff-closures` to show system closure changes
  (pass `--tui`/`-t` to open the interactive `jix diff-closures --tui` auditor directly without `sudo`).
- On NixOS, `diff` also runs `switch-to-configuration dry-activate` to show the systemd units and activation work that a
  switch would perform.
- On nix-darwin, `diff` also lists changed launchd plist definitions. nix-darwin does not provide an activation planner
  equivalent to NixOS `dry-activate`.
- `switch` (`--switch`/`-s`) shows `jix diff-closures`, updates the system profile, and activates the configuration.
- Supports forced switching with `--force`/`-f` (`POG_FORCE=1`).
- On NixOS, `--boot-only` (`POG_BOOT_ONLY=1`) updates the system profile but runs `switch-to-configuration boot` instead
  of `switch`.
- Handles both NixOS and darwin activation flows.

## Typical Usage

```bash
# build the current machine without activating it
hms --build

# preview package and service changes for the current machine
hms --diff

# open the interactive closure diff TUI (no sudo)
hms --tui

# switch the current machine using the repo's preferred helper
hms

# preview a specific host through its hmx output
$(nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes .#hmx.<host>)/bin/switch --diff

# build or switch that host with the same wrapper
$(nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes .#hmx.<host>)/bin/switch build
$(nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes .#hmx.<host>)/bin/switch switch
```

## Source

- `mods/hms.nix`
- [Daily Workflows](/daily-workflows)
