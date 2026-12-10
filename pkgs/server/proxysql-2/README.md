# proxysql-2

This directory packages [ProxySQL](https://github.com/sysown/proxysql) `2.7.4` (the 2.x series), vendored here after upstream nixpkgs dropped `proxysql`.

Upstream ships its pinned third-party C/C++ dependency archives inside `deps/`; this derivation unpacks those archives in `preBuild` so `patchShebangs` can rewrite interpreter paths across every vendored build, and patches the build for Nix install paths and GCC 15+/CMake 4 compatibility.

---

## In this directory

### [default.nix](./default.nix)

Defines the `proxysql-2` derivation, source pin, dependency unpacking, and version smoke check.

### [btree-cstdint.patch](./btree-cstdint.patch)

Adds the missing `<cstdint>` include to `include/btree.h` required by libstdc++ 15+.

### [dont-phone-home.patch](./dont-phone-home.patch)

Disables the background latest-version check thread in `src/main.cpp`.

### [makefiles.patch](./makefiles.patch)

Adapts `Makefile` install destinations to `$out`, forces systemd unit installation, removes redundant `deps/Makefile` archive extraction steps, and sets `-std=gnu17` for vendored C libraries (`libconfig` and the MariaDB C connector) under GCC 15+.
