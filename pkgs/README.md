# pkgs

This directory contains nix packages that I've built that might not be yet ready for nixpkgs proper, or that don't make sense to open as a PR to nixpkgs proper. They are exposed under `legacyPackages.<system>.custom` and merged into `pkgs`, while supported, non-broken derivations without `meta.skipBuild = true` are exposed under `packages.<system>.*` and bundled in `__j_custom`.

---

## In this directory

### [AGENTS.md](./AGENTS.md)

Scoped guidelines for adding, updating, and validating packages under `pkgs/`.

### [ai/](./ai/)

This directory contains packages that are related to the new wave of AI/LLM popularity!

### [cli/](./cli/)

This directory contains cli tools

### [cloud/](./cloud/)

This directory contains tooling related to cloud providers

### [k8s/](./k8s/)

This directory contains tools related to kubernetes

### [lib/](./lib/)

This directory contains derivations that are libraries for other derivations

### [mcp/](./mcp/)

This directory contains Model Context Protocol (MCP) servers

### [misc/](./misc/)

This is a catch-all directory, for anything that doesn't fit nicely into other directories

### [prometheus/](./prometheus/)

This directory contains prometheus exporters

### [server/](./server/)

This directory contains specific servers

### [uv/](./uv/)

This directory contains apps built with uv2nix using my wrapper
