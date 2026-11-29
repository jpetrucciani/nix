# pog

This directory contains overlays that create tools with my [`pog`](https://github.com/jpetrucciani/pog) module!

Because this directory has many modules, this README highlights the most commonly useful ones instead of listing every file.

For the complete list, browse [`mods/pog`](./).

---

## Curated Highlights

### [hex](https://github.com/jpetrucciani/hex)

Hex is a flake input injected in [`default.nix`](../../default.nix) and exposed alongside `hexcast` and `nixrender` via
[`nix.nix`](./nix.nix). It creates Nix-driven abstractions for external configurations such as Kubernetes specs.

### Cloud and Cluster Ops

- [aws.nix](./aws.nix): AWS-focused wrappers for common operations.
- [gcp.nix](./gcp.nix): GCP-focused wrappers for common operations.
- [k8s.nix](./k8s.nix): Kubernetes productivity wrappers.
- [k3s.nix](./k3s.nix): k3s-specific maintenance and operational helpers.
- [helm.nix](./helm.nix): unified `chart_scan` Helm chart scanner (HTTP and OCI) plus `ocihash`.

### Local Development

- [db.nix](./db.nix): local database helpers for postgres, redis, and friends.
- [docker.nix](./docker.nix): docker wrappers for routine container workflows.
- [nix.nix](./nix.nix): Nix environment helpers plus `overlay-diff` and `overlay-check` for focused overlay validation.
- [refresh.nix](./refresh.nix): transactional package refreshers with shared Nix update, build, validation, and atomic
  replacement helpers.
- [ignore.nix](./ignore.nix): reusable gitignore line generators for common stacks (plain attrset, not a `pog` command overlay).
- [hax.nix](./hax.nix): utility `pog` tools such as `mitm2openapi`.
- [general.nix](./general.nix): miscellaneous day-to-day helper commands.

### API and Automation

- [curl.nix](./curl.nix): ergonomic wrappers around curl usage patterns.
- [github.nix](./github.nix): CLI helpers for interacting with GitHub.
- [gitlab.nix](./gitlab.nix): CLI helpers for interacting with GitLab.
- [notion.nix](./notion.nix): wrappers for Notion API interactions.
- [discord.nix](./discord.nix): wrappers for Discord automation tasks.
- [loki.nix](./loki.nix): log query wrappers for Loki endpoints.
- [ssh.nix](./ssh.nix): wrappers around SSH operations.

### Media and Utility Modules

- [ffmpeg.nix](./ffmpeg.nix): media conversion shortcuts around ffmpeg.
- [sound.nix](./sound.nix): sound bite CLI wrappers.
- [ebook.nix](./ebook.nix): ebook tooling helpers.
- [resources/](./resources/): static assets used by selected pog modules.
