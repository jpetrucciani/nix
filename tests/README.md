# tests

This directory contains NixOS module evaluation and VM integration tests wired into `checks` in
[`flake.nix`](../flake.nix).

## Running Tests

CI evaluates the flake with `--no-build`, so run checks locally on `x86_64-linux`:

```bash
nix build .#checks.x86_64-linux.agent-remote-eval
nix build .#checks.x86_64-linux.agent-remote-vm
```

## Contents

### [agent-remote.nix](./agent-remote.nix)

Evaluation assertions and NixOS VM tests for the exported `codex-remote` and `claude-code-remote` modules.
