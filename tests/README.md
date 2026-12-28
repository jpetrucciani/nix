# tests

This directory contains tests for package discovery and NixOS modules.

## Running Tests

Run the package discovery test from the repository root with Nix flakes enabled.

```bash
./tests/package-discovery.sh
```

CI runs this script and builds the module evaluation check. To run both module checks locally on `x86_64-linux`, use
the following commands.

```bash
nix build .#checks.x86_64-linux.agent-remote-eval
nix build .#checks.x86_64-linux.agent-remote-vm
```

## Contents

### [agent-remote.nix](./agent-remote.nix)

Evaluation assertions and NixOS VM tests for the exported `codex-remote` and `claude-code-remote` modules.

### [package-discovery.sh](./package-discovery.sh)

Uses a temporary package tree to verify that [package discovery](../mods/_pkgs.nix) stops at directories containing
`default.nix` and reports every conflicting path when package files or directories share a basename.
