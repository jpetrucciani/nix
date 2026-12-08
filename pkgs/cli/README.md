# cli

This directory contains cli tools.

Because this directory has many entries, this README intentionally highlights representative tools instead of listing every package.

For the complete list, browse [`pkgs/cli`](./).

---

## Curated Highlights

### Developer Workflow

- [concurrently.nix](./concurrently.nix): run multiple commands in parallel.
- [iets.nix](./iets.nix): experimental Rust Nix evaluator from the [upstream flake](https://github.com/numtide/iets).
  Home Manager installs `iets` and aliases `n` to it. On x86_64 Linux, try
  `n eval --json path:.#packages.x86_64-linux.iets.version --timings` from this checkout.
  Native iets commands require full flake attribute paths.
  Package discovery includes it in `__j_custom`, so the existing CI build and cache steps cover it on Linux and macOS.
  Iets currently requires local locked flakes and does not support import from derivation.
- [jix/](./jix/): high-performance Rust Nix evaluator, flake CLI, and instant `direnv` engine with binary-cache hash parity, built-in profiler, semantic derivation diff, linter, LSP, and bundled `$out/share/jix-direnv/direnvrc`.
- [kittybrowser.nix](./kittybrowser.nix) provides `kb`, a browser for terminals that support the kitty graphics protocol.
  Linux uses packaged Chromium by default. On macOS, install Google Chrome in `/Applications` or set `KB_CHROME`.
  On either platform, `KB_CHROME=/path/to/browser` selects a different browser.
- [t-rs.nix](./t-rs.nix): concise text transformation language.

### Cloud and Infrastructure

- [aws-secretsmanager-agent.nix](./aws-secretsmanager-agent.nix): local cached access to AWS Secrets Manager.
- [helm-oci.nix](./helm-oci.nix): list and inspect helm charts in OCI registries.
- [terraform_1-5-5/](./terraform_1-5-5/): patched Terraform 1.5.5 build for legacy workflows.
- [e2b-cli/](./e2b-cli/): command line interface for E2B sandbox workflows, using a versioned npm lock hosted on
  `static.g7c.us`. Run `nix run .#e2b-cli.updateScript` to generate and publish the next lock, update the package,
  build it, and verify the CLI.

### Data and Visualization

- [arrow-tools.nix](./arrow-tools.nix): convert CSV/JSON into Arrow/Parquet data formats.
- [loupe-cli.nix](./loupe-cli.nix): semantic text filters backed by a decision API, with MCP, terminal review, and Parquet support.
  Includes shell completions and a man page. Try `nix shell .#loupe-cli --command loupe --help`.
- [mermaid-rs-renderer.nix](./mermaid-rs-renderer.nix): fast native mermaid rendering.
- [sculta.nix](./sculta.nix): pure-Rust headless 3D polyhedral modeling engine with `sculta`, `sculta-mcp`,
  `sculta-server`, `sculta-print`, and `sculta-cad`.
- [terramaid.nix](./terramaid.nix): render terraform into mermaid diagrams.

### Ops and Diagnostics

- [comcast.nix](./comcast.nix): simulate degraded network conditions locally.
- [rare-go.nix](./rare-go.nix): realtime regex extraction and aggregation.
- [ssacli.nix](./ssacli.nix): HPE Smart Storage Administrator CLI for managing Smart Array RAID and HBA controllers on x86_64 Linux.
- [todo-reminder.nix](./todo-reminder.nix): scan code for TODO deadlines and formatting issues.
