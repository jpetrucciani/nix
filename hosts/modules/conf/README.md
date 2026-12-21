# conf

configuration modules shared by host configs.

## usage

Import the module in a host's `configuration.nix`, then set the matching options.

```nix
imports = [
  ../modules/conf/blackedge.nix
  ../modules/conf/ssh-remote-bind.nix
];
```

---

## In this directory

### [blackedge.nix](./blackedge.nix)

Adds Blackedge-focused auth and access config, including SSSD, Kerberos, LDAP, and related ssh/sudo policies.

### [jix.nix](./jix.nix)

Installs `jix` on NixOS and nix-darwin, writes `/etc/nix/jix.conf`, wires `use jix` (and optional `JIX_OVERRIDE_DIRENV=1` fallback override for `use nix` / `use flake`) into system `direnv` and Home Manager `programs.direnv.stdlib`, and optionally runs the per-user `jixd` daemon via `systemd.user.services.jixd` (NixOS) or `launchd.user.agents.jixd` (nix-darwin) under `conf.jix.*`.

### [nvidia-cuda.nix](./nvidia-cuda.nix)

Adds shared NVIDIA driver, CUDA toolkit, and container runtime config for GPU-capable NixOS hosts or image builds.

### [nvidia-smi-workaround.nix](./nvidia-smi-workaround.nix)

Selects the stable NVIDIA driver with the `nvidia-smi` ELF mapping workaround used by Titan and Polaris.

### [ssh-remote-bind.nix](./ssh-remote-bind.nix)

Provides a persistent reverse-ssh systemd service via `services.ssh-remote-bind.*` options.

### [tekbox.nix](./tekbox.nix)

Installs `tekbox` (with shell completions and manpage) under `conf.tekbox.*`, with optional opt-in applet symlinks (`conf.tekbox.applets`), an isolated `/etc/tekbox/bin` symlink directory, and optional `tekbox-sh` shell registration.

### [wsl-nvidia.nix](./wsl-nvidia.nix)

Shared WSL2, CUDA environment, Docker CDI, and NFS defaults enabled via `conf.wsl-nvidia.enable` for GPU-backed WSL hosts (`voyager`, `milkyway`).
