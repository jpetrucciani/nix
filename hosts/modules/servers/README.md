# servers

This directory contains misc servers implemented as nix modules!

---

## In this directory

### [ace-step.nix](./ace-step.nix)

A GPU-backed NixOS service for the [ACE-Step](https://github.com/ace-step/ACE-Step-1.5) music generation API.

The module keeps checkpoints and generated output under `/var/lib/ace-step`, uses a separate writable cache, and can
download the bundled model before starting the API. GPU visibility, eager loading, and the language-model planner are
configurable:

```nix
{
  imports = [ ../modules/servers/ace-step.nix ];

  services.ace-step = {
    enable = true;
    address = "0.0.0.0";
    port = 8012;
    gpuDevice = "0";
    languageModel = {
      enable = true;
      model = "acestep-5Hz-lm-1.7B";
      backend = "vllm";
    };
  };
}
```

### [agy-remote.nix](./agy-remote.nix)

Run the Antigravity CLI Remote Control daemon directly under systemd as a user service. Import
`nixosModules.agy-remote` or the module file directly. The module defaults to `pkgs.antigravity-cli`.

```nix
{ pkgs, ... }:
{
  services.agy-remote = {
    enable = true;
    user = "alice";
    extraPackages = with pkgs; [ git openssh nix ];
  };
}
```

The unit executes `agy remote-control serve` with `AGY_CLI_DISABLE_AUTO_UPDATE=1` instead of invoking
`agy remote-control start`, which writes an unmanaged `~/.config/systemd/user/antigravity-cli-daemon.service` unit.
Before enabling this module on a host with an existing imperative daemon, stop it with `agy remote-control stop` as the
service user. Running two daemons simultaneously triggers a WebChannel reconnect loop; the unit checks for active
`antigravity-cli-daemon.service` and `agy-remote-control.service` units before launching.

Authenticate once as the service user by running `agy`. The daemon reads auth state under `~/.gemini` and persists CLI
preferences in `~/.gemini/antigravity-cli/settings.json`. To check the machine's label, run `agy remote-control status`
as the service user. Update `antigravity-cli` through Nix rather than `agy update`.

```sh
systemctl --user status agy-remote
journalctl --user -u agy-remote -f
```

### [bezel-tumbler.nix](./bezel-tumbler.nix)

Run tumbler workers for a bezel control plane. Each instance is a worker identity in its own rootless Podman container
(own host user and UID, read-only root, the host Nix daemon for repo dev environments) that dials out to bezel over a
websocket, claims tasks, runs a coding agent harness (codex and claude are predefined), and opens PRs/MRs as its own
forge identity. The default package is `pkgs.tumbler`, a static binary release.

```nix
{
  imports = [ ../modules/servers/bezel-tumbler.nix ];
  virtualisation.oci-containers.backend = "podman";

  services.bezel-tumbler = {
    enable = true;
    bezelUrl = "ws://100.95.106.112:7700/v1/worker";
    # On PATH in every instance; `instances.<name>.packages` and `harnesses.<name>.packages` add more.
    packages = with pkgs; [ gh jq ripgrep ];
    instances.example = {
      uid = 32102;
      tokenFile = "/run/agenix/tumbler-example-token";
      git = {
        email = "tumbler+example@example.dev";
        sshKeyFile = "/run/agenix/tumbler-example-ssh";
      };
      harnesses = [ "codex" ];
      forges."github.com" = {
        kind = "github";
        tokenFile = "/run/agenix/tumbler-example-github";
        repos = [ "jpetrucciani/*" ];
      };
    };
  };
}
```

### [buzz-agents.nix](./buzz-agents.nix)

Run a shared fleet of Buzz ACP agents in Podman containers. Each host runs the enabled agents whose `host` matches its
`networking.hostName`, with separate UIDs, persistent homes, GitHub identities, runtime packages, and agenix secrets.

Import this module alongside agenix and configure `services.buzz-agents` with a relay URL, secrets directory, and agents.
The default package is `pkgs.buzz`, which builds upstream's `sprig` multicall binary and exposes the Buzz commands.
The host Nix store is mounted read-only; `nix.enable` controls access to the host Nix daemon. Shared MCP servers require
a `mcpBridge` command that reads the rendered `BUZZ_MCP_CONFIG` file.

### [clef-flash.nix](./clef-flash.nix)

Serve Cloudflare Clef-Flash's native `/v1/systemone` decision API on an explicitly selected GPU.
The default is NF4, one active GPU batch of up to four records, four queued requests, a 5 ms collection window,
and a 16,384-token input and padded batch limit. Full-length inputs run alone under that batch budget.
Tune `maxBatchSize`, `maxBatchTokens`, `batchWaitMs`, and `maxQueuedRequests` through `services.clef-flash`.
The batch token budget must cover `maxInputTokens`; set `maxBatchSize = 1` and `batchWaitMs = 0` to disable batching.
Provision the model at `services.clef-flash.modelPath` before starting the service, with files readable by `clef-flash`.
The service runs offline and keeps state in `/var/lib/clef-flash` and caches in `/var/cache/clef-flash`.

Check the deployed service with `curl -fsS http://HOST:PORT/health`.
The response reports fast-kernel availability, batch limits, completed batches and requests, and the largest completed batch.
See the [server guide](https://github.com/jpetrucciani/clef-flash-server#readme) for download and request examples.

### [claude-code-remote.nix](./claude-code-remote.nix)

Run a Claude Code Remote Control endpoint for each configured workspace. Import
`nixosModules.claude-code-remote` or the module file directly.

```nix
{ pkgs, ... }:
{
  services.claude-code-remote = {
    enable = true;
    user = "alice";
    workingDirectory = "/home/alice/projects";
    extraPackages = with pkgs; [ git openssh nix ];
    instances.example = {
      workingDirectory = "/home/alice/projects/example";
      name = "Example";
      spawn = "worktree";
      capacity = 8;
    };
  };
}
```

As the service user, run `claude auth login` and `claude auth status`. In each configured directory, run
`claude` to accept workspace trust, then run `claude remote-control` interactively to complete any first-use prompts.
Use the same `CLAUDE_CONFIG_DIR` in both environments if you override it. Stop the interactive endpoint before
starting the associated unit. Sign in to the same Claude account and organization in the mobile app and open Code.
For ordinary interactive sessions, Claude also supports the optional `remoteControlAtStartup` setting.
[Claude Remote Control documentation](https://code.claude.com/docs/en/remote-control)

The default `same-dir` instance starts up to 32 sessions in its configured directory. Use a named instance for a
project when it needs its own working directory for CLAUDE.md, local permissions, or MCP. The module starts worktree
instances with every on-demand session in its own worktree. Claude checks for a Git repository or worktree hooks at
startup and archives server sessions on stop when running without a pre-created session. Use `spawn = "session"`
for a single session or `defaultInstance.enable = false` to run only named instances.
[Claude session modes and resuming sessions](https://code.claude.com/docs/en/remote-control#start-a-remote-control-session)

```sh
systemctl --user status claude-code-remote claude-code-remote-example
journalctl --user -u claude-code-remote -f
```

### [clockbound.nix](./clockbound.nix)

Run the ClockBound daemon to synchronize the system clock and make bounded timestamps available to local clients.
Import `nixosModules.clockbound` or the module file directly, then set `services.clockbound.enable = true;`.
With plain nixpkgs, set `services.clockbound.package = inputs.cfg.packages.${pkgs.stdenv.hostPlatform.system}.clockbound;`
using your flake input name.

The module disables the default `systemd-timesyncd`. Disable any explicitly enabled NTP daemon before enabling ClockBound.
Set `services.clockbound.settings` to provide TOML settings such as extra NTP sources. After activation, use
`systemctl status clockbound` and `cbctl status` to check the service and clock synchronization.

### [codex-remote.nix](./codex-remote.nix)

Run one managed Codex app-server for the account. Import `nixosModules.codex-remote` or the module file directly.
The module defaults to `pkgs.codex-latest` from this repo. With plain nixpkgs, set
`package = inputs.cfg.packages.${pkgs.stdenv.hostPlatform.system}.codex-latest;` using your input name.

```nix
{ pkgs, ... }:
{
  services.codex-remote = {
    enable = true;
    user = "alice";
    extraPackages = with pkgs; [ git openssh nix ];
  };
}
```

The managed daemon uses the account's existing Codex state and Unix control socket. Each thread can have its own working
directory. The module sets Codex's remote-control and daemon updater preferences in mutable settings and uses the
Nix store executable directly. Keep `autoUpdate` disabled. Changing the service's package changes the executable
on the next service start, including after a rollback.

As the service user, use the configured package and the same `CODEX_HOME` as the unit. Export your `codeHome`
override in that shell if you set one. Run `codex login` if needed and check `codex login status`. Before adopting
an existing daemon, finish any active work and stop it with `codex app-server daemon stop`. From then on, use
`systemctl --user` for daemon lifecycle commands.

```sh
systemctl --user status codex-remote
journalctl --user -u codex-remote -f
codex app-server daemon version
codex remote-control pair --help
codex remote-control pair
```

Run pairing interactively after the daemon starts. Keep the short-lived code private. The installed CLI has a
manual pairing command, and pairing requires a corresponding entry point in your ChatGPT mobile client.
[Codex managed daemon documentation](https://github.com/openai/codex/blob/main/codex-rs/app-server-daemon/README.md)

The remote control modules (`agy-remote`, `claude-code-remote`, and `codex-remote`) use the existing account and
outbound provider connections. Lingering defaults to on and starts the
account's entire systemd user manager at boot. Check it with `loginctl show-user "$USER" -p Linger`. On rebuild,
check service status before explicitly restarting a changed unit. A restart can interrupt active sessions.

Use `extraPackages` for tools the service needs. The service PATH includes Nix packages and user and system profiles.
Use an explicit dev-shell wrapper if a workspace requires one. For boot-time Git and SSH, arrange noninteractive
credentials or set `SSH_AUTH_SOCK` to a stable socket that exists when the service needs it. Put nonsecret variables
in `environment` and secrets in user-readable runtime files with restrictive permissions, listed in `environmentFiles`.

Remote sessions have the account's workspace access, subject to each agent's normal permissions and sandbox.
Protect the mobile account and review the provider's remote-session data handling. Stop the unit to disconnect
the host and use the provider's account controls to revoke a lost device.

### [dagu.nix](./dagu.nix)

Run the [Dagu](https://github.com/dagucloud/dagu) workflow engine with its embedded web UI, scheduler, and optional
gRPC coordinator. Import `nixosModules.dagu` or the module file directly. The module defaults to `pkgs.dagu`, listens
on `127.0.0.1:8080` in `start-all` mode with `auth.mode = "builtin"`, and stores state under `/var/lib/dagu`.

```nix
{ pkgs, ... }:
{
  imports = [ ../modules/servers/dagu.nix ];

  services.dagu = {
    enable = true;
    host = "0.0.0.0";
    port = 8080;
    timezone = "America/New_York";
    extraPackages = with pkgs; [ bash coreutils curl git jq ];
    dags.hello = {
      description = "Hourly health ping";
      schedule = "0 * * * *";
      steps = [
        {
          name = "greet";
          command = "echo hello from dagu";
        }
      ];
    };
  };
}
```

Put secrets in `environmentFiles` or file-backed settings (`*_file` fields under `settings`) so secret material does not
enter the Nix store. The module also backs the `pkgs.snowball.dagu` portable systemd bundle.

### [goto.nix](./goto.nix)

a service to run + watch a local executable

### [h2o-lightning-4b.nix](./h2o-lightning-4b.nix)

Serve the [H2O-Lightning-4B](https://huggingface.co/h2oai/h2o-lightning-4b) `/v1/systemone` decision API through the
packaged shim and a private vLLM backend. The backend listens on loopback, with a separately configurable `vllmPort`.

```nix
{
  imports = [ ../modules/servers/h2o-lightning-4b.nix ];

  services.h2o-lightning-4b = {
    enable = true;
    address = "0.0.0.0";
    port = 8015;
    gpuDevice = "1";
    gpuMemoryUtilization = 0.6;
  };
}
```

Titan uses these settings in place of Clef-Flash. After deployment, check `curl -fsS http://titan:8015/health`.
The service downloads the package's pinned model revision on first start and keeps Hugging Face models under
`/var/lib/h2o-lightning-4b/huggingface`, with runtime caches in `/var/cache/h2o-lightning-4b`.
The dedicated service user does not reuse models downloaded into your home directory. Set `model` to a provisioned
local directory readable by `h2o-lightning-4b` to reuse weights. `maxModelLen` controls the context limit, `extraArgs`
passes additional vLLM flags, and `environmentFiles` accepts runtime credentials such as `HF_TOKEN`.
`openFirewall` opens only the decision API port.

### [hermes-agent.nix](./hermes-agent.nix)

Multi-instance Hermes Agent service with per-agent rootless Podman sandboxes

Each instance has its own host user, Podman storage, Hermes state, CLI home,
secret environment, package set, network, and bind-mount allowlist. The
container runs Hermes' `local` terminal backend inside the outer Podman sandbox.

See the [bootstrap guide](../../../docs/hermes-agent.md) for initial setup,
plain-state credentials, and running commands inside a container.
The module installs `hermes_podman`; use `hermes_podman coder shell` for an
interactive login shell in the coder container.

Set `instances.<name>.enableNix = true` to include the host's Nix client,
read-only store and daemon socket mounts, Nix environment, flake registry, and
`nix-daemon.socket` service dependencies. It defaults to `false`.

```nix
{ config, pkgs, ... }:
{
  imports = [ ../modules/servers/hermes-agent.nix ];

  age.secrets = {
    hermes-coder-env = {
      file = ./secrets/hermes-coder-env.age;
      owner = "hermes-coder";
      group = "hermes-coder";
      mode = "0400";
    };
    hermes-coder-ssh = {
      file = ./secrets/hermes-coder-ssh.age;
      owner = "hermes-coder";
      group = "hermes-coder";
      mode = "0400";
    };
    hermes-research-env = {
      file = ./secrets/hermes-research-env.age;
      owner = "hermes-research";
      group = "hermes-research";
      mode = "0400";
    };
  };

  services.hermes-agent = {
    enable = true;
    instances = {
      coder = {
        uid = 32001;
        packages = with pkgs; [
          gh
          github-mcp-server
          openssh
        ];
        environmentFiles = [ config.age.secrets.hermes-coder-env.path ];
        settings = {
          terminal = {
            backend = "local";
            cwd = "/workspace/cfg";
            env_passthrough = [ "GITHUB_TOKEN" ];
          };
          mcp_servers.github = {
            command = "github-mcp-server";
            args = [ "stdio" ];
            env.GITHUB_PERSONAL_ACCESS_TOKEN = "\${env:GITHUB_TOKEN}";
          };
          tool_loop_guardrails.hard_stop_enabled = true;
        };
        mounts = {
          "/workspace/cfg" = {
            source = "/srv/hermes/coder-workspace";
            readOnly = false;
          };
          "/var/lib/hermes/home/.ssh/id_ed25519" = {
            source = config.age.secrets.hermes-coder-ssh.path;
          };
        };
        cpus = "2";
        memory = "4g";
      };

      research = {
        uid = 32002;
        environmentFiles = [ config.age.secrets.hermes-research-env.path ];
        mounts."/research".source = "/srv/research";
      };
    };
  };
}
```

Secret environment files use Podman's `KEY=value` format. They are read at
service start and must be readable by the instance user. Keep MCP secrets in the
environment file, then reference them from `settings.mcp_servers.<name>.env` as
shown above so Hermes' MCP environment filter passes only the intended values.
Host filesystem permissions still apply to bind mounts. Make writable workspace
directories owned by the instance user/group, or grant access through
`supplementaryGroups`; the module deliberately does not chown arbitrary mounts.

### [hyperinkling.nix](./hyperinkling.nix)

Serve Inkling 2 Mini on one NVIDIA sm_86 GPU with the pinned HyperInkling Docker image. Enable Docker and
`hardware.nvidia-container-toolkit`, then provision the [GPTQ checkpoint](https://huggingface.co/Pentium95/Inkling-2-Mini-W4A16-g128-gptq)
at `services.hyperinkling.modelPath`. The module mounts the checkpoint read-only and persists compilation caches
under `/var/lib/hyperinkling`.

The API defaults to `127.0.0.1:8021` and serves `inkling-2-mini` with vision and DSpark enabled. Set `gpuDevice`
to select the GPU, `contextSize` to bound the automatically sized context, and `parallel` to set the sequence limit.
To enable CPU prefix caching, set `cpuCacheGiB` and increase `sharedMemoryGiB` to cover it and the vision processor
cache. For API authentication, set `environmentFile` to a runtime file containing `VLLM_API_KEY`.

### [infinity.nix](./infinity.nix)

[infinity](https://github.com/michaelfeil/infinity) embeddings server

### [maya-inkling-mini.nix](./maya-inkling-mini.nix)

Runs Maya's API for Inkling 2 Mini. Place the
[Unsloth UD-Q4_K_XL GGUF](https://huggingface.co/unsloth/Inkling-2-Mini-GGUF) and optional
[Thinking Machines DSpark weights](https://huggingface.co/thinkingmachines/Inkling-2-Mini) somewhere
the service user can read. At startup the service extracts the tokenizer into its runtime directory.
It uses a dedicated system user and listens on `127.0.0.1:18000` by default.

```nix
{
  imports = [ ../modules/servers/maya-inkling-mini.nix ];

  services.maya-inkling-mini = {
    enable = true;
    cudaArchitectures = [ "86" ];
    gpuDevice = "0";
    modelPath = "/srv/models/Inkling-2-Mini-UD-Q4_K_XL.gguf";
    vision.mmprojPath = "/srv/models/mmproj-BF16.gguf";
    drafterPath = "/srv/models/mtp.safetensors";
    contextSize = 262144;
  };
}
```

To load an existing Maya tokenizer, set `tokenizerDir` to its directory. For an authenticated
endpoint, provide `MAYA_API_KEY` in a runtime file referenced by `environmentFiles`.

Set `vision.mmprojPath` to the local `mmproj-BF16.gguf` from the Unsloth model repository to enable
image input. The module uses the CPU encoder by default. Set `vision.cudaSupport = true` to run the
encoder on the model's CUDA GPU. Both `vision.mmprojPath` and `drafterPath` are optional.

### [minifluxng.nix](./minifluxng.nix)

miniflux

### [obligator.nix](./obligator.nix)

[obligator](https://github.com/lastlogin-net/obligator) service

### [poglets.nix](./poglets.nix)

This NixOS module contains a service for [poglets](https://github.com/jpetrucciani/poglets)

### [proxysql.nix](./proxysql.nix)

nixos module for [proxysql](https://github.com/sysown/proxysql)

### [quartz.nix](./quartz.nix)

Run the [Quartz](https://github.com/jpetrucciani/quartz) dual-head multimodal inference server (`quartz serve`) with optional automatic Hugging Face model pulls (`qz pull`).

The module defaults to `127.0.0.1:8080`, uses `pkgs.quartz.cuda` on `x86_64-linux` when `backend` is not `"cpu"`, and stores pulled checkpoints and LoRA sidecars under `/var/lib/quartz/models`.

```nix
{
  imports = [ ../modules/servers/quartz.nix ];

  services.quartz = {
    enable = true;
    address = "0.0.0.0";
    port = 8017;
    backend = "cuda";
    gpuDevice = "1";
    modelPreset = "4b-int8";
  };
}
```

Set `modelPath` to serve an existing local checkpoint instead of pulling a preset. Pass `apiKeyFile` or `environmentFiles` (for `QUARTZ_API_KEY` or `HF_TOKEN`) when exposing the server outside a trusted network.

### [questdb.nix](./questdb.nix)

### [semaphore.nix](./semaphore.nix)

NixOS module for [Semaphore UI](https://github.com/semaphoreui/semaphore)

### [sglang-omni.nix](./sglang-omni.nix)

Multi-instance SGLang-Omni servers. Each entry produces a namespaced systemd unit such as
`sglang-omni-tts.service`:

```nix
{
  imports = [ ../modules/servers/sglang-omni.nix ];

  services.sglang-omni = {
    enable = true;
    instances.tts = {
      modelPath = "Qwen/Qwen3-TTS-12Hz-1.7B-Base";
      pipelineConfigClass = "Qwen3TTSPipelineConfig";
      port = 8011;
      extraEnvironment.CUDA_VISIBLE_DEVICES = "0";
    };
  };
}
```

### [strata.nix](./strata.nix)

Runs the Strata CUDA API server as `strata.service`. For Inkling 2 Mini on an RTX 5090, import the
module and select the CUDA target and model.

```nix
{
  imports = [ ../modules/servers/strata.nix ];

  services.strata = {
    enable = true;
    cudaArchitectures = [ "120" ];
    gpuDevices = [ 0 ];
    family = "inkling-2-mini";
    model = "SQ-20";
    contextSize = 32768;
  };
}
```

The API defaults to `127.0.0.1:8080`. The first start downloads and prepares the weights under
`/var/lib/strata/data` by default. To use a prepared run config, set `prepare = false` and
point `configFile` at it.

### [titanite.nix](./titanite.nix)

NixOS module for the Titanite DNS resolver

### [viz.nix](./viz.nix)

NixOS module for the Viz live-rendered Markdown notebook server

### [whisper-cpp.nix](./whisper-cpp.nix)

Multi-instance whisper.cpp HTTP servers with one model, port, settings attrset, and systemd unit per entry. Use
`pkgs.whisper-cpp-cuda-latest` plus the GPU groups for CUDA-backed instances:

```nix
{
  imports = [ ../modules/servers/whisper-cpp.nix ];

  services.whisper-cpp = {
    enable = true;
    package = pkgs.whisper-cpp-cuda-latest;
    supplementaryGroups = [
      "video"
      "render"
    ];
    instances.large-v3-turbo = {
      model = "/var/lib/whisper-cpp/models/ggml-large-v3-turbo.bin";
      port = 8080;
      settings = {
        threads = 8;
        language = "auto";
      };
    };
  };
}
```

### [zinc.nix](./zinc.nix)

This NixOS module contains a service for [zinc](https://github.com/zinclabs/zincsearch)
