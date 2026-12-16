# mods

This directory contains my overlays for nixpkgs, but configured in a way that others can reuse specific parts of my overlays if they'd like to use this repo as a source.

---

## In this directory

### [hax/](./hax/)

Backing modules and Python linter configuration (`docker.nix`, `python-script/`) consumed by `mods/hax.nix`.

### [lang/](./lang/)

This directory contains package sets for specific languages that I overlay functionality on top of, like [vlang](https://vlang.io/) and [nim](https://nim-lang.org)

### [patches/](./patches/)

This directory contains path-named overrides for patching nixpkgs packages.

### [pkgs/](./pkgs/)

Manual package overlays that are imported by `overlays.nix` rather than auto-discovered from `pkgs/` or auto-built in CI.

### [pog/](./pog/)

This directory contains overlays containing tools with my [`pog`](https://github.com/jpetrucciani/pog) module! The pog module can create powerful, best practices CLI tools.

### [python/](./python/)

This directory provides my python package overlays.

### [snowball/](./snowball/)

This directory contains some snowball-related resources.

### [\_pkgs.nix](./_pkgs.nix)

This overlay allows me to load the custom packages I've built in my [pkgs/](../pkgs/) directory

### [bashbible.nix](./bashbible.nix)

This overlay contains the bashbible implemented entirely in nix attr sets.

### [ci-tools.nix](./ci-tools.nix)

Evaluates the packages for the CI tool cache from pinned nixpkgs and their specific overlays.

### [containers.nix](./containers.nix)

this overlay injects [nix2container](https://github.com/nlewo/nix2container) into scope

### [fake_platform.nix](./fake_platform.nix)

This overlay allows us to fake the build platform to attempt to build packages on unsupported OSes.

### [final.nix](./final.nix)

This overlay acts as the last overlay, allowing me to add attributes after every other overlay in this repo

### [foundry.nix](./foundry.nix)

This overlay provides a way to build foundry docker images with nix

### [hashers.nix](./hashers.nix)

This overlay provides shorthand commands for generating rev/sha256 combos for common repos I touch.

### [hax.nix](./hax.nix)

This overlay provides the `hax` library, which contains useful functions and other packages and configurations.

### [hms.nix](./hms.nix)

This overlay provides more packages and scripts for use in my setup. This is also used in my repo's modified comma, exposing the binaries and scripts in this overlay directly through comma.

### [java.nix](./java.nix)

Provides `stinkyJdk`, which adds certificates to a JDK trust store.

### [jfmt.nix](./jfmt.nix)

Shared formatter settings and wrapper for cfg's `jfmt` package and the CI formatter.

### [jix.nix](./jix.nix)

Native `builtins.jix.*` acceleration overlay with upstream Nix fallbacks. Exposes `jixLib` and accelerates `lib.recursiveUpdate` and `lib.generators.toTOML` when evaluating with `jix`.

### [lang.nix](./lang.nix)

This overlay provides new helpers for programming languages (like [vlang](https://vlang.io/) and [nim](https://nim-lang.org)). These helpers provide a default set of packages, and a way to build environments that link these packages into the build environment.

### [mk-g7c-binary-release.nix](./mk-g7c-binary-release.nix)

Shared builder and refresh script for raw, platform-specific binaries hosted on `static.g7c.us`.
Callers always get a `refreshScript` that accepts an explicit version or reads the package's plain-text `latest`
endpoint. Set `enableAutoUpdate = true` only after that endpoint is live to expose it as `updateScript` for scheduled
discovery.

### [ocaml/](./ocaml/)

This directory contains OCaml-specific overlay packages and helpers.

### [override.nix](./override.nix)

This overlay provides some overrides/fixes for various packages

### [py_madness.nix](./py_madness.nix)

This overlay is where I create wrappers around other tools to simplify using some of the attempts to simplify python tooling via nix

### [snowball.nix](./snowball.nix)

This overlay provides `snowball`, a fun way to package up some (snow)flakes and throw it at another operating system!
