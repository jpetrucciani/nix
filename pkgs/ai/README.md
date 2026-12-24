# ai

This directory contains packages that are related to the new wave of AI/LLM popularity!

---

## In this directory

### [agent-deck.nix](./agent-deck.nix)

[`agent-deck`](https://github.com/asheshgoplani/agent-deck) is a terminal session manager for AI coding agents. One TUI for Claude, Gemini, OpenCode, Codex, and more

### [audio-cpp.nix](./audio-cpp.nix)

[`audio.cpp`](https://github.com/0xShug0/audio.cpp) is a high-performance C++ audio inference framework powered by ggml

The default build uses CPU inference on Linux and Metal on macOS. CUDA and ROCm builds are available as
`audio-cpp.cuda` and `audio-cpp.rocm`, respectively.

### [clef-flash-server.nix](./clef-flash-server.nix)

An NF4 CUDA server for Cloudflare Clef-Flash's native typed decision API. The implementation and build setup
live in [clef-flash-server](https://github.com/jpetrucciani/clef-flash-server); this package fetches
[v0.1.1](https://github.com/jpetrucciani/clef-flash-server/releases/tag/v0.1.1) with Python 3.13 by default.
The release includes fast CUDA kernels and automatic batching. Build with
`nix build .#clef-flash-server`; WSL driver support is available as `clef-flash-server.wsl`.

### [codex-acp-latest.nix](./codex-acp-latest.nix)

Latest packaged [`@agentclientprotocol/codex-acp`](https://github.com/agentclientprotocol/codex-acp) ACP adapter, wrapped to invoke `codex-latest` instead of upstream nixpkgs's older `codex`.

### [codex-latest.nix](./codex-latest.nix)

Latest packaged Codex release with its matching Rusty V8 archive and generated binding. Run `nix run .#codex-latest.refreshScript` to refresh and validate it.

### [codex-nix-daemon.patch](./codex-nix-daemon.patch)

Makes the Codex daemon use the Nix-packaged binary and disables its automatic updater.

### [genai-toolbox.nix](./genai-toolbox.nix)

[`genai-toolbox`](https://github.com/googleapis/genai-toolbox) is an open source MCP server for databases, designed and built with enterprise-quality and production-grade usage in mind

### [geode.nix](./geode.nix)

geode is an experimental semantic indexing tool

Run `nix run .#geode.refreshScript -- VERSION` to refresh every platform artifact. Once the plain-text
`https://static.g7c.us/geode/latest` endpoint is published, `VERSION` may be omitted.

### [geode.json](./geode.json)

Pinned release version and platform hashes consumed by the package.

### [glimmer-turbo.nix](./glimmer-turbo.nix)

[`glimmer-turbo`](https://github.com/NevermindNilas/glimmer-turbo) is a CUDA-patched `llama.cpp` build for
Muse Glimmer 1.5 30B with compact INT4 kernels, lossless DFlash-2 draft trees, and attention optimizations.
It targets `sm_86` (Ampere) by default; `.ampere`, `.ada`, and `.blackwell` select `sm_86`, `sm_89`, and
`sm_120`, or override `cudaArchitectures`. Set `SPEC_TREE_N=32` and `SPEC_TREE_GROW=0.01,0.5,0.8,0.1` with
`llama-server` (`-np 1 -ctk q8_0 -ctv q8_0 --spec-type draft-dflash`) to enable draft-tree decoding.

### [h2o-lightning-4b](./h2o-lightning-4b/)

Helpers that patch the decision shim to reject oversized input and verify context limits against a running vLLM backend.

### [h2o-lightning-4b.nix](./h2o-lightning-4b.nix)

[`H2O-Lightning-4B`](https://huggingface.co/h2oai/h2o-lightning-4b) is a decision model exposed through a
Jev-compatible API. This derivation combines the existing [`vllm`](../uv/vllm.nix) package with upstream's
Python shim, `h2o_lightning_shim.py`, which uses only the standard library, and its prompt and calibration config. It supports
`choice` questions with option probabilities, yes/no questions (`noul`), and ordinal `score` questions,
including image inputs.

The default package uses native Linux vLLM; `h2o-lightning-4b.wsl` uses `vllm.wsl` and its WSL CUDA driver setup.
Both pin the shim, config, and default model revision to upstream v1.2.3
(`542e9eff5ce7e5d69eb457fbe54abb535992ab20`). Nix packages the launcher and shim; vLLM downloads model weights
into the Hugging Face cache at runtime. Use `--model /path/to/h2o-lightning-4b` to serve a local model directory.
Serving the model requires an NVIDIA GPU with enough memory for the weights and context cache.

Build or run from the repository root:

```bash
# Native Linux
nix build .#h2o-lightning-4b
nix run .#h2o-lightning-4b

# WSL
nix build .#h2o-lightning-4b.wsl
nix run .#h2o-lightning-4b.wsl
```

The launcher starts a private vLLM backend on `127.0.0.1:8000` and the decision API on `127.0.0.1:8741`.
It stops both processes when interrupted, and stops the remaining process if either exits. Point a Jev-compatible
client at the shim's base URL, `http://127.0.0.1:8741`; decisions use `POST /v1/systemone` and model discovery uses
`GET /v1/models`. `GET /health` returns HTTP 200 once the shim has verified the backend's model and label tokens.

```bash
curl --fail http://127.0.0.1:8741/health

curl --fail http://127.0.0.1:8741/v1/systemone \
  -H 'Content-Type: application/json' \
  -d '{
    "state": "Checkout returns HTTP 500 for every customer. No orders are completing.",
    "questions": {
      "priority": {
        "type": "choice",
        "instructions": "Which priority fits this incident?",
        "criteria": {
          "p1": "A revenue path is fully down",
          "p2": "Degraded but still working",
          "p3": "Cosmetic issue"
        }
      }
    }
  }'
```

Read the selected option from `answers.priority.choice` and the distribution from
`answers.priority.probabilities`. Wait for `/health` to succeed before submitting decisions.

The wrapper accepts these flags and environment variables:

| Flag                       | Environment variable | Default                                              |
| -------------------------- | -------------------- | ---------------------------------------------------- |
| `--host`                   | `SHIM_HOST`          | `127.0.0.1`, decision API bind address               |
| `--port`                   | `SHIM_PORT`          | `8741`, decision API port                            |
| `--vllm-port`              | `VLLM_PORT`          | `8000`, private backend port                         |
| `--vllm-url`               | `SHIM_VLLM`          | Unset; starts a managed backend                      |
| `--model`                  | `MODEL`              | `h2oai/h2o-lightning-4b`                             |
| `--revision`               | `MODEL_REVISION`     | Pinned model revision above                          |
| `--max-model-len`          | `MAX_LEN`            | `40960`                                              |
| `--gpu-memory-utilization` | `GPU_UTIL`           | `0.90`                                               |
| `--config`                 | `SHIM_CONFIG`        | Pinned upstream `serve_config.json` in the Nix store |

To expose the decision API on other interfaces, pass `--host 0.0.0.0`; the managed vLLM backend stays on loopback.
Pass additional vLLM arguments after `--`:

```bash
nix run .#h2o-lightning-4b.wsl -- --gpu-memory-utilization 0.80 -- --tensor-parallel-size 2
```

If the model is already served as `h2oai/h2o-lightning-4b`, run only the shim with `--vllm-url`:

```bash
nix run .#h2o-lightning-4b -- --vllm-url http://127.0.0.1:8000
```

This mode leaves backend lifecycle management to the caller and rejects additional vLLM arguments.
The launcher defaults `VLLM_USE_FLASHINFER_SAMPLER=0`, matching upstream: decisions read label log-probabilities
without sampling. Set that variable explicitly to override it.

### [hyperinkling.nix](./hyperinkling.nix)

Launch [HyperInkling](https://github.com/Pento95/HyperInkling) on one NVIDIA sm_86 GPU with `hyperinkling`.
The package pins the upstream Docker image by digest. Docker fetches the image on first use, and the GPTQ
checkpoint lives outside the Nix store. Run `nix run .#hyperinkling -- --image` to print the pinned reference.

### [ingine.nix](./ingine.nix)

Ingine serves Inkling 2 Mini on an RTX 5090 with CUDA 13.4, DSpark speculative decoding, and image input.
Download the checkpoint listed in the installed `share/ingine/runtime-manifest.json` to a local model directory.
[Pinned checkpoint](https://huggingface.co/satellitedown/Inkling-2-Mini-abliterated-ingine/tree/cea73d67cd0e424c14c8b5cd276a9a2c2a5d7cbd)

Start with 128K context on WSL.

```bash
model=/path/to/Inkling-2-Mini
nix run .#ingine.wsl -- \
  --engine --model-dir "$model" --ablation "$model/inkling-2-mini-abliterated.safetensors" \
  --dense-fp8 --kv-fp8 --spec --max-ctx 131072 --park-mb 0
```

The API listens on `http://127.0.0.1:8003/v1` by default.

### [jeeves.nix](./jeeves.nix)

[`jeeves`](https://github.com/robinovitch61/jeeves) is an AI agent conversation history browser

### [kimi-code.nix](./kimi-code.nix)

[`kimi-code`](https://github.com/MoonshotAI/kimi-code) is an AI coding agent for the terminal

### [llama-cpp-latest.nix](./llama-cpp-latest.nix)

Latest llama.cpp release with the web UI dependency set. Run `nix run .#llama-cpp-latest.refreshScript` to refresh and validate it.

### [maestro-go.nix](./maestro-go.nix)

[`maestro`](https://github.com/pluja/maestro) converts natural language instructions into cli commands with LLMs

### [maya-inkling-mini.nix](./maya-inkling-mini.nix)

[Maya Inkling Mini](https://github.com/alesha-pro/maya-inkling-mini) serves the Unsloth `UD-Q4_K_XL` GGUF
with CUDA. The package provides `maya-ik2`, `maya-serve`, and `maya-prepare`. The default and
`.ampere` target `sm_86`. The `.ada`, `.blackwell`, and `.wsl` variants follow the Strata package conventions.

`maya-prepare --gguf PATH --out DIR` writes the tokenizer under `DIR/tokenizer` using Maya's Inkling chat
template. Set the engine and tokenizer paths in a [Maya run config](https://github.com/alesha-pro/maya-inkling-mini/blob/cc41ab12af88e8c57b0f36250997f28f8763a3cf/docs/inkling2-mini/ik2-mini-text.json)
and pass it to `maya-serve --config CONFIG.json`, or use the
[NixOS module](../../hosts/modules/servers/maya-inkling-mini.nix).

`maya-inkling-mini.vision` provides the CPU `maya-vision` encoder. `maya-inkling-mini.visionCuda`
builds it for the package's CUDA architectures. For a standalone server, set `vision.exe`,
`vision.model`, and `vision.mmproj` in the run config to the encoder, model GGUF, and
`mmproj-BF16.gguf` paths. Set `vision.gpu` and `vision.resident` to `true` for the CUDA encoder.

### [quartz.nix](./quartz.nix)

[`quartz`](https://github.com/jpetrucciani/quartz) is a pure-Rust dual-head multimodal inference server for Gemma 4.

The default package builds `quartz-server` with CUDA dynamic loading on `x86_64-linux` and Metal on `aarch64-darwin`, wrapped with `curl`, `ffmpeg-headless`, and `python3`. On `x86_64-linux`, `quartz.cuda` and `quartz.wsl` wrap `quartz` with the CUDA runtime libraries (`libnvrtc`, `libcudart`, `libcublas`) and the native NixOS or WSL NVIDIA driver path. Run `nupdate quartz` or `nix run .#refresh_quartz` to update `quartz` and `qz` together.

### [strata.nix](./strata.nix)

[`Strata`](https://github.com/Niko1221/Strata) serves Qwen Flash-Next and Inkling 2 Mini through OpenAI- and Anthropic-compatible APIs.
The CUDA 13.0 build targets `sm_86`, covering Polaris's RTX A6000 and Titan's RTX 3090s. It includes the native engine,
Python server and model preparation tools. Model weights and writable state stay outside the Nix store.

| Package                    | Native CUDA target | Hardware               |
| -------------------------- | ------------------ | ---------------------- |
| `strata` / `strata.ampere` | `sm_86`            | RTX A6000, RTX 3090    |
| `strata.ada`               | `sm_89`            | RTX 4090, RTX 6000 Ada |
| `strata.blackwell`         | `sm_120`           | RTX 5090               |

Each variant has a `.wsl` passthrough that selects WSL's driver libraries and `nvidia-smi`, for example
`nix build .#strata.blackwell.wsl`. WSL and native Linux variants share the compiled engine for their architecture.
Custom targets remain available through `strata.override { cudaArchitectures = [ "86" "89" "120" ]; }`.

```bash
nix build .#strata

# Explicitly download and prepare a text-only Flash-Next IQ2_XS model. This can download tens of GB.
mkdir -p "$HOME/strata"
STRATA_INSTALL_DIR="$HOME/strata" ./result/bin/strata-prepare \
  --family qwen --model IQ2_XS --gpu 0 --context 32768 --data-dir "$HOME/strata/data"

./result/bin/strata serve --config "$HOME/strata/strata-iq2_xs.json" --host 127.0.0.1 --port 8080
```

`strata-prepare` prepares models without starting a server or installing another engine. Its default configuration
directory is the current directory; `STRATA_INSTALL_DIR` selects another writable directory. Preparation writes the
packaged engine's absolute path and driver library directory into the run config. Verification markers for imported
model files live under `STRATA_INSTALL_DIR/marks`. `strata-engine` exposes the native engine directly.
The guided `strata launch` and upstream component updater are not the Nix installation path. GPU inference and memory
requirements still need validation on the target host; a successful local build does not establish model fit.

### [whisper-cpp-latest.nix](./whisper-cpp-latest.nix)

Latest semver whisper.cpp release. Run `nix run .#whisper-cpp-latest.refreshScript` to refresh and validate it.
CUDA builds are available as `whisper-cpp-cuda` and `whisper-cpp-cuda-latest`.
