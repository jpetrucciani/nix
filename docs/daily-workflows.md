# Daily Workflows

This page is the short operational guide for trying the repo locally. It is intentionally practical.

## Explore Outputs

```bash
nix flake show
```

## Rebuild the Current Machine

If your local setup has `hms` available:

```bash
# build and print the candidate system path
hms build

# preview system closure and service changes
hms diff

# build and activate, also the default when no action is given
hms switch
hms
```

Equivalent behavior is defined in `mods/hms.nix`. `hms switch` pulls `origin main` before building (pass `--no-pull` to
skip pulling), while `hms build` and `hms diff` operate on the local checkout without pulling (pass `--pull` to pull
first).

For both [`hms` and `hmx.<host>`](/tooling/hms-and-hmx), `build` and `diff` leave the system profile unchanged and
never activate the candidate. A plain `diff` shows system closure changes with `jix diff-closures`, then previews service
changes for the target platform.

- On NixOS, `switch-to-configuration dry-activate` shows which systemd units a switch would affect and what activation
  work it would perform.
- On nix-darwin, `diff` compares launchd plist definitions in the system profile and the candidate build. It lists changed
  files without predicting which services would restart.

Use `hms --tui` (or `-t`) to open `jix diff-closures --tui` without `sudo`. This interactive preview shows only closure
changes and skips both the NixOS activation plan and the Darwin plist comparison.

## Build or Switch a Specific Host

```bash
# build explicit host switch helper
nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes .#hmx.<host>

# build, diff, or switch through the host-specific wrapper
$(nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes .#hmx.<host>)/bin/switch build
$(nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes .#hmx.<host>)/bin/switch diff
$(nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes .#hmx.<host>)/bin/switch switch
```

## Build a Host Without Switching

```bash
nix build .#nixosConfigurations.<host>.config.system.build.toplevel
nix build .#darwinConfigurations.<host>.system
```

## Build a Package

```bash
nix build .#<package-name>
```

Examples:

```bash
nix build .#zaddy
nix build .#llama-cpp-latest
```

## Inspect and Test the Local Overlay Delta

Compare every top-level attribute declared by the local overlay stack with the exact `nixpkgs` revision in
`flake.lock`:

```bash
nix run .#overlay-diff
nix run .#overlay-diff -- --overrides
nix run .#overlay-diff -- --json
```

For one overridden derivation, compare its derivation closure with the pinned upstream derivation:

```bash
nix run .#ndiff -- concurrently
```

Build only named attributes from that manifest:

```bash
nix run .#overlay-check -- concurrently obscura caddy
```

Use `--dry-run` to inspect the build plan. `--all` builds every supported, non-broken package discovered under
`pkgs/`; packages with `meta.skipBuild = true` stay out of that batch.

The flake exposes this focused derivation set under `packages`, and keeps the complete overlayed nixpkgs universe
under `legacyPackages`. Normal commands such as `nix build .#bun` still fall back to `legacyPackages`.

## Regenerate and Preview Docs

```bash
cd docs
bun run docs:gen
bun run docs:dev
```

## Run Repo Checks

```bash
nix flake check --no-build --no-write-lock-file
nix run .#jfmt -- --ci
nix run .#check-doc-links
nix run .#check-readme-index
nix run .#check-vale
```

Because CI evaluates the flake with `--no-build`, build relevant checks under `checks.<system>` locally when touching
modules, `pog` scripts, or `snowball` bundles:

```bash
nix build .#checks.x86_64-linux.check-nixup
nix build .#checks.x86_64-linux.check-pog-scripts
nix build .#checks.x86_64-linux.module-options-nixos
nix build .#checks.x86_64-linux.module-options-darwin
nix build .#checks.x86_64-linux.agent-remote-eval
nix build .#checks.x86_64-linux.snowball-script
```

To evaluate every supported custom package, including heavy packages that are excluded from `__j_custom`:

```bash
nix eval --json --no-write-lock-file \
  .#lib.customPackageDrvPaths.$(nix eval --raw --impure --expr builtins.currentSystem) >/dev/null
```

## Read More About the Helpers

- [hms and hmx](/tooling/hms-and-hmx)
- [pog](/tooling/pog)
- [Script Outputs](/tooling/scripts)
