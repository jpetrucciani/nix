# server

This directory contains specific servers

---

## In this directory

### [argus-rs.nix](./argus-rs.nix)

[argus](https://github.com/jpetrucciani/argus) is a customizable http request logger with prometheus metrics

### [clockbound.nix](./clockbound.nix)

Packages the ClockBound time synchronization daemon and its `cbctl` status tool for x86-64 and arm64 Linux.
[ClockBound source](https://github.com/aws/clock-bound)

### [dagu.nix](./dagu.nix)

[dagu](https://github.com/dagucloud/dagu) is a compact, portable, and language-agnostic workflow engine with an embedded React web UI.

### [epimetheus.nix](./epimetheus.nix)

[epimetheus](https://github.com/jpetrucciani/epimetheus) is a swiss army knife prometheus exporter capable of watching json/csv/yaml files and providing prometheus metrics

### [hasura-batteries.nix](./hasura-batteries.nix)

[hasura-batteries](https://github.com/RocketsGraphQL/hasura-batteries) is a service that runs alongside Hasura GraphQL engine giving it superpowers like Authentication

### [obligator.nix](./obligator.nix)

[obligator](https://github.com/lastlogin-net/obligator) is an OIDC server designed for self-hosters

### [obscura.nix](./obscura.nix)

[obscura](https://github.com/h4ckf0r0day/obscura) is the headless browser for AI agents and web scraping

Run `nix run .#obscura.updateScript` to refresh the pinned Linux and macOS release archives.

### [obscura.json](./obscura.json)

Pinned release version and platform archive metadata consumed by the package.

### [palantir.nix](./palantir.nix)

Cross-platform fleet telemetry and signed-RPC agent for Saruman.

Run `nix run .#palantir.refreshScript` to refresh the pinned Linux and macOS static binaries from
`https://static.g7c.us/palantir/latest`.

### [palantir.json](./palantir.json)

Pinned release version and platform hashes consumed by the package.

### [picomq.nix](./picomq.nix)

[PicoMQ](https://github.com/picomq/picomq) provides durable real-time streams over HTTP backed by S3-compatible object storage

### [poglets.nix](./poglets.nix)

[poglets](https://github.com/jpetrucciani/poglets) is a TCP tunneling system

### [pogocache.nix](./pogocache.nix)

[pogocache](https://github.com/tidwall/pogocache) is fast caching software focused on low latency and CPU efficiency

Run `nix run .#pogocache.updateScript` to refresh the pinned static Linux and macOS release archives.

### [pogocache.json](./pogocache.json)

Pinned release version and platform archive metadata consumed by the package.

### [proxysql-2/](./proxysql-2/)

[ProxySQL](https://github.com/sysown/proxysql) is a high-performance MySQL proxy (2.x series, vendored after nixpkgs removal).

### [rdpgw.nix](./rdpgw.nix)

[rdpgw](https://github.com/bolkedebruin/rdpgw) is a Remote Desktop Gateway in Go for deploying on Linux/BSD/Kubernetes

Run `nix run .#rdpgw.updateScript` to follow the fork's `add_go_sum` branch, refresh both hashes, and validate the
candidate build before replacing the package expression.

### [rdpgw-help.patch](./rdpgw-help.patch)

Makes RDpgw treat an already-rendered help request as a successful exit instead of panicking.

### [semaphore.nix](./semaphore.nix)

[semaphore](https://github.com/semaphoreui/semaphore) is a web UI for Ansible, Terraform/OpenTofu, PowerShell, and shell tasks

### [smoothmq.nix](./smoothmq.nix)

[smoothmq](https://github.com/poundifdef/SmoothMQ) is a drop-in replacement for SQS designed for great developer experience and efficiency

### [titanite.nix](./titanite.nix)

titanite is a policy-aware DNS service for homelabs and small production networks

Run `nix run .#titanite.refreshScript -- VERSION` to refresh every platform artifact. Once the plain-text
`https://static.g7c.us/titanite/latest` endpoint is published, `VERSION` may be omitted.

### [titanite.json](./titanite.json)

Pinned release version and platform hashes consumed by the package.

### [tumbler.nix](./tumbler.nix)

tumbler runs coding agent workers for a bezel control plane.

Run `nix run .#tumbler.refreshScript -- VERSION` to refresh the pinned platform artifact. Once the plain-text
`https://static.g7c.us/tumbler/latest` endpoint is published, `VERSION` may be omitted.

### [tumbler.json](./tumbler.json)

Pinned release version and platform hashes consumed by the package.

### [viz.nix](./viz.nix)

viz is an experimental markdown+mermaid scratch pad server

Run `nix run .#viz.refreshScript -- VERSION` to refresh every platform artifact. Once the plain-text
`https://static.g7c.us/viz/latest` endpoint is published, `VERSION` may be omitted.

### [viz.json](./viz.json)

Pinned release version and platform hashes consumed by the package.
