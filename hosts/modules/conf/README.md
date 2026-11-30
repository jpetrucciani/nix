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

### [nvidia-cuda.nix](./nvidia-cuda.nix)

Adds shared NVIDIA driver, CUDA toolkit, and container runtime config for GPU-capable NixOS hosts or image builds.

### [nvidia-smi-workaround.nix](./nvidia-smi-workaround.nix)

Selects the stable NVIDIA driver with the `nvidia-smi` ELF mapping workaround used by Titan and Polaris.

### [ssh-remote-bind.nix](./ssh-remote-bind.nix)

Provides a persistent reverse-ssh systemd service via `services.ssh-remote-bind.*` options.

### [wsl-nvidia.nix](./wsl-nvidia.nix)

Shared WSL2, CUDA environment, Docker CDI, and NFS defaults enabled via `conf.wsl-nvidia.enable` for GPU-backed WSL hosts (`voyager`, `milkyway`).
