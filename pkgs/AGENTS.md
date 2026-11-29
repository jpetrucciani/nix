# Packages Guidelines

## Discovery & Exposure

- `mods/_pkgs.nix` recursively discovers derivations under `pkgs/<category>/`. Once a subdirectory contains
  `default.nix`, discovery stops recursing inside that subdirectory and imports `default.nix` as the package.
- Supported, non-broken derivations from `pkgs/` without `meta.skipBuild = true` are exposed under
  `packages.<system>.*` and bundled into `.__j_custom` (built in `.github/workflows/build.yml`).
- All derivations (including `meta.skipBuild = true` heavy/CUDA packages and helper attrsets) remain accessible via
  `legacyPackages.<system>.*` and `legacyPackages.<system>.custom.*`.
- Manual overlay modules that should stay outside automatic `pkgs/` discovery belong in `mods/pkgs/`.

## Updaters & Releases

- Packages exposing `passthru.updateScript` (without `passthru.skipUpdate = true` or `meta.skipBuild = true`) are
  discovered automatically by `lib.autoUpdatePackages.<system>` and updated by `.github/workflows/update_pkgs.yml`.
- Raw binary releases hosted on `static.g7c.us` use `mkG7cBinaryRelease` (`mods/mk-g7c-binary-release.nix`), which
  provides `refreshScript` (and optional `updateScript` when `enableAutoUpdate = true`).
- Transactional package refreshers live in `mods/pog/refresh.nix`.

## Validation & Docs

- Build new or edited packages locally (`nix build .#<name>`) and run `nix run .#overlay-check -- <name>` or
  `nix run .#ndiff -- <name>` for overrides.
- For heavy packages marked `meta.skipBuild = true`, verify evaluation with:
  `nix eval --json --no-write-lock-file .#lib.customPackageDrvPaths.x86_64-linux >/dev/null`.
- Update the category `README.md` under `## In this directory` whenever adding, renaming, or removing files in `pkgs/`.
- Run `nix run .#jfmt -- --ci` and `nix run .#check-readme-index`.
