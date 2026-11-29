# terra

This is one of my larger NixOS servers, hosting Caddy (`zaddy`), Vaultwarden, Obligator, Viz, ntfy, Audiobookshelf,
k3s, and related internal services.

## bootstrap

```bash
# load nixos iso
# nixos-up
sudo nix-shell https://nix.cobi.dev/os-up

# generate ssh key, add to github
ssh-keygen -o -a 100 -t ed25519 -C "jacobi@terra"

# clone repo
nix-shell -p git
git clone git@github.com:jpetrucciani/nix.git ~/cfg
cd ~/cfg

# initial switch. after this, you can use just `hms` to update!
$(nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes ~/cfg#hmx.terra)/bin/switch
```

---

## In this directory

### [api.nix](./api.nix)

Python service environment and systemd configuration for the local API running on `terra`.

### [configuration.nix](./configuration.nix)

This file defines the OS configuration and hosted services for `terra`.

### [hardware-configuration.nix](./hardware-configuration.nix)

This is an auto-generated file by the NixOS install process that configures disks and hardware modules for `terra`.
