# cy1-nix-01

This is a NixOS work machine on the BlackEdge network. It inherits the shared `hosts/common.nix` base, enables the `conf.blackedge` module, and carries a few network and storage choices that are specific to that environment.

## What Is Special Here

- uses internal `blackedge.local` search domains and runs `titanite` policy-aware DNS
- mounts shared CIFS storage (`/mnt/win`) and enables NFS client support
- exposes a tailnet SOCKS proxy via `common.tailnetSocks`
- runs the `goblin` instances of `bezel-tumbler` and `hermes-agent`
- keeps the firewall disabled because it lives on a trusted internal network

---

## In this directory

### [configuration.nix](./configuration.nix)

This file defines the machine configuration, imports the shared host base, and enables the BlackEdge-specific module and network/storage settings.

### [hardware-configuration.nix](./hardware-configuration.nix)

This file contains the generated hardware profile for the machine.
