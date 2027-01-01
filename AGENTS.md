# Repository Guidelines

Scoped guidelines for subdirectories with specialized conventions:

- [pkgs/AGENTS.md](./pkgs/AGENTS.md) — custom package discovery, `meta.skipBuild`, updaters, and overlay validation.
- [hosts/AGENTS.md](./hosts/AGENTS.md) — host wiring, `hosts/constants.nix`, modules, and system checks.
- [docs/AGENTS.md](./docs/AGENTS.md) — VitePress docs, generated indexes, Vale rules, and `README.md` index checks.

## Project Structure & Module Organization

- `flake.nix`, `default.nix`, `overlays.nix`, `home.nix`, `scripts.nix`: core entrypoints for the flake, pinned nixpkgs,
  overlays, Home Manager config, and checked repo scripts.
- `docs/`: VitePress docs source, including curated guides plus gitignored generated reference indexes.
- `hosts/`: per-machine NixOS and nix-darwin configs; auto-imported bases live in `hosts/global.nix`, `hosts/base.nix`,
  `hosts/global_darwin.nix`, `hosts/common_darwin.nix`, and `hosts/base_darwin.nix`, while `hosts/common.nix` is a
  shared helper attrset imported by hosts.
- `hosts/modules/`: reusable NixOS/Darwin modules grouped by domain (`conf/`, `darwin/`, `exporters/`, `games/`,
  `servers/`).
- `mods/`: overlays and helper modules, including `mods/patches/` (path-named package patches), `mods/pkgs/` (manual
  package overlays), `mods/pog/`, `mods/lang/`, `mods/python/`, `mods/ocaml/`, and `mods/snowball/`.
- `pkgs/`: custom derivations auto-discovered by `mods/_pkgs.nix` (overlays live in `mods/`).
- `examples/` and `scripts/`: usage examples and repo helper scripts.
- `tests/`: NixOS module evaluation and VM integration tests (`tests/agent-remote.nix`).
- `secrets/`: encrypted secrets managed with agenix (do not commit plaintext).

## Build, Test, and Development Commands

- Agent sessions use noninteractive shells, which do not run direnv's prompt hook. From the repository root, run repo
  tools through `direnv exec .`, for example `direnv exec . jfmt --ci <paths>`, to load the dev shell's PATH.
- `nix develop`: enter the dev shell (includes `bun`, `jfmt`, and `nixup`).
- `nix flake show`: inspect available outputs, apps, and package names.
- `nix run .#jfmt -- --ci`: run the repo formatter and linters in CI mode.
- `nix run .#check-doc-links`: validate local markdown links (fast app backed by `lib.ciTools`; also available as
  `.#scripts.check_doc_links`).
- `nix run .#check-readme-index`: validate `README.md` directory indexes (also `.#scripts.check_readme_index`).
- `nix run .#check-vale`: run offline Vale prose linting over tracked Markdown files (also `.#scripts.check_vale`).
- `nix run .#overlay-diff`: inspect top-level overlay additions and overrides compared with pinned nixpkgs.
- `nix run .#overlay-check -- <attr>...`: build named overlay attributes (`--all` builds eligible `pkgs/` packages).
- `nix run .#ndiff -- <attr>`: diff an overridden derivation closure against pinned upstream nixpkgs.
- `nix build .#nixosConfigurations.voyager.config.system.build.toplevel`: build a specific Linux host.
- `nix build .#darwinConfigurations.pluto.system`: build a macOS host config.
- `cd docs && bun run docs:build`: regenerate gitignored `docs/reference/generated-*.md` (via `bun run docs:gen`) and
  build the VitePress site.
- `nix flake check`: evaluate all outputs and build the `checks` (CI runs `nix flake check --no-build`, so the checks
  themselves are only built locally).
- `nix build .#checks.x86_64-linux.<name>`: build a single check, e.g. `check-pog-scripts`, `agent-remote-eval`, or
  `snowball-script`.

## Bezel demo

Run `bash -c "$(bun -p 'require("./.bezel.toml").demo.packages.cmd')"` in the dev shell.
The demo reads the local flake and lists Linux custom packages and automatic update targets from `pkgs/` and `mods/`.

## Coding Style & Naming Conventions

- Follow existing Nix formatting and structure; use two-space indentation where present.
- Run `jfmt` whenever touching Nix, JS/TS, Markdown, YAML, JSON, Python, or Bash files. `mods/jfmt.nix` runs
  `nixpkgs-fmt`, `deadnix`, `statix`, `oxfmt` (2-space indent, 120 columns, single quotes, trailing commas), `black`,
  `shellcheck`, and `shfmt`.
- Module and package files use descriptive, lowercase names (e.g., `hosts/modules/servers/minifluxng.nix`).

## Testing Guidelines

- The flake `checks` output is the test suite: `check-nixup` (`nixup` template generation, parse validation, and
  template package attribute checks), `check-pog-scripts` (shellcheck over pog scripts),
  `module-options-nixos`/`module-options-darwin` (module option evaluation), `agent-remote-eval`/`agent-remote-vm`
  (exported remote agent module tests in `tests/agent-remote.nix`), and the 16 `snowball-*` packaging tests (`api`,
  `api-uv`, `earlyoom`, `nvme-exporter`). Build the checks relevant to your change, plus a targeted `nix build` of the
  affected host or module.
- CI runs `.github/workflows/check.yml` (`nix flake check --no-build`, fast flake checks `check-nixup`,
  `check-pog-scripts`, `module-options-nixos`, `module-options-darwin`, and `agent-remote-eval`, `jfmt --ci`,
  `bun run docs:build`, `check-doc-links`, `check-readme-index`, `check-vale`), `.github/workflows/build.yml` (evaluates
  `lib.customPackageDrvPaths.<system>` and builds sharded `__j_custom_targets` on `x86_64-linux` and `aarch64-darwin`),
  and `.github/workflows/host_check.yml` (weekly / manual NixOS host closure build and cache warm). Heavy `snowball-*`
  and `agent-remote-vm` checks remain local.
- When adding packages, prefer a local build of that derivation to validate dependencies, and verify
  `nix eval --json --no-write-lock-file .#lib.customPackageDrvPaths.<system>` for `meta.skipBuild = true` packages.
- When touching docs or READMEs, run `nix run .#check-doc-links`, `nix run .#check-readme-index`,
  `nix run .#check-vale`, and `cd docs && bun run docs:build`.

## Commit & Pull Request Guidelines

- Commit messages are short and imperative; recent history often uses patterns like `automatic update ...` or
  `update <area>`.
- Keep commits scoped (one host/module per change when reasonable).
- PRs should describe the affected hosts/modules, list the commands run, and note any manual validation.
- Never include decrypted secrets; updates must stay within `secrets/*.age` and `secrets/secrets.nix`.

## Security & Configuration Notes

- Secrets are encrypted with agenix; see `secrets/README.md` for workflow details.
- Host lists and shared constants live in `hosts/constants.nix`; update there when adding machines.
