# darwin

this directory contains modules for nix-darwin!

---

## In this directory

### [3proxy.nix](./3proxy.nix)

a nix-darwin launchd module for running [3proxy](https://github.com/3proxy/3proxy)!

### [default.nix](./default.nix)

This file auto-imports nix modules in this directory along with shared cross-platform modules such as
[conf/jix.nix](../conf/jix.nix) and [servers/palantir.nix](../servers/palantir.nix).

### [infinity.nix](./infinity.nix)

a nix-darwin launchd module for running the [infinity](https://github.com/michaelfeil/infinity) text embeddings API!

### [koboldcpp.nix](./koboldcpp.nix)

a nix-darwin launchd module for running [`koboldcpp`](https://github.com/LostRuins/koboldcpp) in server mode!

### [llama-server.nix](./llama-server.nix)

a nix-darwin launchd module for running [`llama-cpp`](https://github.com/ggerganov/llama.cpp) in server mode!

### [mlx-vlm-api.nix](./mlx-vlm-api.nix)

a nix-darwin launchd module for running [mlx-vlm](https://github.com/Blaizzy/mlx-vlm) in API mode!

### [ollama.nix](./ollama.nix)

a nix-darwin launchd module for running [ollama](https://github.com/ollama/ollama) in server mode
