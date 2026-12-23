# hosts

This directory contains concrete machine definitions, shared host defaults, and reusable host modules.

Most entries here are one of three things:

- a NixOS host directory with `configuration.nix` and `hardware-configuration.nix`
- a nix-darwin host directory with `configuration.nix`
- a shared profile or helper file used by several machines

---

## In this directory

### [AGENTS.md](./AGENTS.md)

Scoped guidelines for editing hosts, shared defaults, and modules under `hosts/`.

### [agent-remote.nix](./agent-remote.nix)

Shared account, environment, and systemd settings for the Antigravity, Codex, and Claude Remote Control modules.

### [base.nix](./base.nix)

Shared NixOS host defaults (Home Manager wiring, `conf.jix`, hostname, timezone, `NIX_HOST`, `nixPath`, sudo, `jacobi` user defaults, and base services) auto-imported by `nixosConfigurations`.

### [base_darwin.nix](./base_darwin.nix)

Shared nix-darwin host defaults (Home Manager wiring, `conf.jix`, timezone, `NIX_HOST`, `darwinConfig`, `nixPath`, and `jacobi` user defaults) auto-imported by `darwinConfigurations`.

### [cy1-nix-01/](./cy1-nix-01/)

This is a NixOS work machine on the BlackEdge network.

### [edge/](./edge/)

This is a large VM-oriented NixOS host.

### [foundry/](./foundry/)

This directory contains the shared image-builder profile used for cloud images and ISOs.

### [luna/](./luna/)

This is a bare-metal physical nixos server!

### [m1max/](./m1max/)

This is my work M1 Max MacBook, managed with nix-darwin and Home Manager.

### [milkyway/](./milkyway/)

This is a NixOS install running on top of WSL2.

### [modules/](./modules/)

Additional modules for use in the NixOS and nix-darwin host configurations.

### [neptune/](./neptune/)

This is a bare-metal nixos server.

### [phobos/](./phobos/)

This is an experimental nixos install inside a VM.

### [pluto/](./pluto/)

This is my personal M5 Max MacBook, managed with nix-darwin and Home Manager.

### [polaris/](./polaris/)

This is a _large_ bare-metal nixos server with dual rtx a6000s!

### [styx/](./styx/)

This is an M2 Ultra Mac Studio server managed with nix-darwin.

### [terra/](./terra/)

This is one of my larger NixOS machines.

### [titan/](./titan/)

This is a bare-metal nixos server with a modern dedicated GPU!

### [voyager/](./voyager/)

This is a NixOS install running on top of WSL2.

### [common.nix](./common.nix)

Shared helper attribute set imported by NixOS and nix-darwin configurations for common environment setup and services.

### [common_darwin.nix](./common_darwin.nix)

Shared defaults auto-imported by nix-darwin machines.

### [constants.nix](./constants.nix)

Shared host names, ports, machine groups, and key material.

### [global.nix](./global.nix)

Shared base packages, Nix settings, and activation diffs auto-imported by NixOS hosts.

### [global_darwin.nix](./global_darwin.nix)

Shared base packages, Nix settings, and activation diffs auto-imported by nix-darwin hosts.

### [jet-status.bash](./jet-status.bash)

The bash prompt hook that sends git, k8s, nix, venv, timing and exit status to jet's status bar, sourced by `home.nix`.
