# cli

This directory contains cli tools.

Because this directory has many entries, this README intentionally highlights representative tools instead of listing every package.

For the complete list, browse [`pkgs/cli`](./).

---

## Curated Highlights

### Developer Workflow

- [back9.nix](./back9.nix): Plan 9-style remote compute (`fore`), `/nix/store` injection (`wedge`), and `/net` borrowing (`hook` + `back9-stub`) built from source with `buildTektite`, including bash, fish, and zsh completions and manpages.
- [blood.nix](./blood.nix): Blood store-backed, zero-GC systems programming language compiler (`blood`, `blood-dev`, bundled `std-store`, and `BLOOD_CC` Clang wrapper; prebuilt GitHub release with `mkGitHubReleaseUpdater`).
- [concurrently.nix](./concurrently.nix): run multiple commands in parallel.
- [jix/](./jix/): high-performance Rust Nix evaluator, flake CLI, and instant `direnv` engine with binary-cache hash parity, built-in profiler, semantic derivation diff, linter, LSP, and bundled `$out/share/jix-direnv/direnvrc`.
  Home Manager installs `jix` and aliases `n` to it. Run `nix run .#refresh_jix` to bump both `jix` and `jix-static` together.
- [jix-static.nix](./jix-static.nix): prebuilt PGO static binary release of `jix` hosted on `static.g7c.us` (`mkG7cBinaryRelease`, single-path closure on Linux with `jix-lsp`, `jix-comma`, shell completions, and `$out/share/jix-direnv/direnvrc`). Run `nix run .#refresh_jix` to update both `jix` and `jix-static`, or `nix run .#jix-static.refreshScript` to sync `jix-static.json` alone from `static.g7c.us/jix/latest`.
- [kittybrowser.nix](./kittybrowser.nix) provides `kb`, a browser for terminals that support the kitty graphics protocol.
  Linux uses packaged Chromium by default. On macOS, install Google Chrome in `/Applications` or set `KB_CHROME`.
  On either platform, `KB_CHROME=/path/to/browser` selects a different browser.
- [t-rs.nix](./t-rs.nix): concise text transformation language.
- [tekbox.nix](./tekbox.nix): 130-applet static Unix toolkit and injectable POSIX shell built from source with `buildTektite`, including bash, fish, and zsh completions, the `tekbox(1)` manpage, isolated symlinks in `$out/libexec/tekbox/bin`, and `passthru.withApplets` for `bin/` symlink environments.
- [tektite.nix](./tektite.nix): Tektite systems programming language compiler, standard library, and bundled cross-target runtime sysroots (prebuilt GitHub release with `mkGitHubReleaseUpdater`; use `buildTektite` from `mods/lang.nix` to build Tektite packages).

### Cloud and Infrastructure

- [aws-secretsmanager-agent.nix](./aws-secretsmanager-agent.nix): local cached access to AWS Secrets Manager.
- [helm-oci.nix](./helm-oci.nix): list and inspect helm charts in OCI registries.
- [terraform_1-5-5/](./terraform_1-5-5/): patched Terraform 1.5.5 build for legacy workflows.
- [e2b-cli/](./e2b-cli/): command line interface for E2B sandbox workflows, using a versioned npm lock hosted on
  `static.g7c.us`. Run `nix run .#e2b-cli.refreshScript` to generate and publish the next lock, update the package,
  build it, and verify the CLI.

### Data and Visualization

- [arrow-tools.nix](./arrow-tools.nix): convert CSV/JSON into Arrow/Parquet data formats.
- [loupe-cli.nix](./loupe-cli.nix): semantic text filters backed by a decision API, with MCP, terminal review, and Parquet support.
  Includes shell completions and a man page. Try `nix shell .#loupe-cli --command loupe --help`.
- [qz.nix](./qz.nix): pure-Rust multimodal CLI client for [Quartz](https://github.com/jpetrucciani/quartz) inference servers, wrapped with `ffmpeg-headless` for video and clip workflows. Run `nupdate quartz` or `nupdate qz` to update `quartz` and `qz` together.
- [mermaid-rs-renderer.nix](./mermaid-rs-renderer.nix): fast native mermaid rendering.
- [hullyeah.nix](./hullyeah.nix): zero-dependency pure-Rust headless 3D mesh conditioner, pure-quad retopology, UV
  atlas, and convex collision hull engine with `hullyeah` and `hullyeah-mcp`.
- [sculta.nix](./sculta.nix): pure-Rust headless 3D polyhedral modeling engine with `sculta`, `sculta-mcp`,
  `sculta-server`, `sculta-print`, and `sculta-cad`.
- [terramaid.nix](./terramaid.nix): render terraform into mermaid diagrams.

### Ops and Diagnostics

- [comcast.nix](./comcast.nix): simulate degraded network conditions locally.
- [dell-idrac-tools.nix](./dell-idrac-tools.nix): Dell iDRAC Tools (`racadm`) CLI for managing Dell PowerEdge iDRAC controllers on x86_64 Linux.
- [rare-go.nix](./rare-go.nix): realtime regex extraction and aggregation.
- [ssacli.nix](./ssacli.nix): HPE Smart Storage Administrator CLI for managing Smart Array RAID and HBA controllers on x86_64 Linux.
- [todo-reminder.nix](./todo-reminder.nix): scan code for TODO deadlines and formatting issues.
