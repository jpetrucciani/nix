# Hosts & Modules Guidelines

## Wiring & Shared Files

- Register NixOS and nix-darwin hosts in `hosts/constants.nix` (`machines.nixos` and `machines.darwin`).
- Every NixOS host automatically imports `hosts/global.nix`, `hosts/base.nix`, and `agenix.nixosModules.default` in
  `flake.nix`.
- Every nix-darwin host automatically imports `hosts/global_darwin.nix`, `hosts/common_darwin.nix`,
  `hosts/base_darwin.nix`, and all modules listed by `hosts/modules/darwin/default.nix`.
- `hosts/common.nix` is a shared helper attribute set (not a NixOS module) imported manually by both NixOS and
  nix-darwin hosts.
- `hosts/foundry/` is the OS image profile backing `osImages.*` in `flake.nix`, not a regular host output.
- Top-level `nixosModules` (`agy-remote`, `codex-remote`, `claude-code-remote`) are exported in `flake.nix` and tested in
  `tests/agent-remote.nix`.

## Validation & Docs

- Build affected hosts directly:
  - Linux: `nix build .#nixosConfigurations.<host>.config.system.build.toplevel`
  - macOS: `nix build .#darwinConfigurations.<host>.system`
- When touching modules under `hosts/modules/`, build the option evaluation checks locally:
  - `nix build .#checks.x86_64-linux.module-options-nixos`
  - `nix build .#checks.x86_64-linux.module-options-darwin`
- When touching `hosts/agent-remote.nix`, `agy-remote.nix`, `codex-remote.nix`, or `claude-code-remote.nix`, run:
  - `nix build .#checks.x86_64-linux.agent-remote-eval`
  - `nix build .#checks.x86_64-linux.agent-remote-vm`
- Keep `hosts/README.md`, `hosts/<name>/README.md`, and `hosts/modules/<group>/README.md` indexes under
  `## In this directory` aligned with directory entries, then run `nix run .#check-readme-index`.
- Never commit plaintext secrets; encrypt all host secrets in `secrets/*.age` and list recipients in
  `secrets/secrets.nix`.
