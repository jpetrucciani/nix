# Unified NixOS & nix-darwin module for the Palantir fleet telemetry and signed-RPC agent.
moduleArgs@{ config
, lib
, options
, pkgs
, ...
}:
let
  cfg = config.services.palantir;
  isWsl = config.wsl.enable or false;
  hasNvidia =
    !isWsl
    && builtins.elem "nvidia" (config.services.xserver.videoDrivers or [ ]);
  nvidiaPkg = config.hardware.nvidia.package or null;
  hasPodman =
    (config.virtualisation.podman.enable or false)
    || (
      (config.virtualisation.oci-containers.backend or "") == "podman"
      && (config.virtualisation.oci-containers.containers or { }) != { }
    );
  podmanPkg = config.virtualisation.podman.package or null;
  flake = moduleArgs.flake or config._module.args.flake or null;
  machine-name = moduleArgs.machine-name or config._module.args.machine-name or null;
  defaultHost =
    if machine-name != null then
      machine-name
    else if (config.networking.hostName or null) != null then
      config.networking.hostName
    else
      "unknown";
  rawRev =
    if cfg.gitRev != "" then
      cfg.gitRev
    else if flake != null then
      (flake.rev or flake.dirtyRev or "")
    else
      "";
  rev = lib.removeSuffix "-dirty" rawRev;
  dirty =
    if cfg.dirty != null then
      cfg.dirty
    else if cfg.gitRev != "" then
      lib.hasSuffix "-dirty" cfg.gitRev
    else if flake != null then
      !(flake ? rev)
    else
      true;
  builtAt =
    if cfg.builtAt != "" then
      cfg.builtAt
    else if flake != null && flake ? lastModifiedDate then
      flake.lastModifiedDate
    else
      "";
  args = [
    "${cfg.package}/bin/palantir"
    "--saruman"
    cfg.sarumanUrl
    "--data-dir"
    cfg.dataDir
    "--rollup-secs"
    (toString cfg.rollupSecs)
    "--flush-secs"
    (toString cfg.flushSecs)
  ] ++ lib.optionals (cfg.gpuSecs != 60) [
    "--gpu-secs"
    (toString cfg.gpuSecs)
  ] ++ lib.optionals (cfg.pubkey != "") [
    "--pubkey"
    cfg.pubkey
  ] ++ lib.optionals (cfg.pubkeyNext != "") [
    "--pubkey-next"
    cfg.pubkeyNext
  ] ++ cfg.extraArgs;
in
{
  options.services.palantir = {
    enable = lib.mkEnableOption "Palantir fleet telemetry and signed-RPC agent";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.palantir;
      defaultText = lib.literalExpression "pkgs.palantir";
      description = "Palantir agent package to run.";
    };

    sarumanUrl = lib.mkOption {
      type = lib.types.str;
      default = "wss://saruman.cobi.dev/v1/agent";
      description = "Tailscale WebSocket endpoint for the Saruman orchestrator.";
    };

    pubkey = lib.mkOption {
      type = lib.types.str;
      default = "807a30bc197907be7155c89bb8987863b19a3431cd7831f4e38496eb16a3a347";
      description = "Primary 32-byte Ed25519 command verification public key (hex) for slot 0.";
    };

    pubkeyNext = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Optional rotation 32-byte Ed25519 command verification public key (hex) for slot 1.";
    };

    flakeAttr = lib.mkOption {
      type = lib.types.str;
      default = defaultHost;
      defaultText = lib.literalExpression "config.networking.hostName";
      description = "Flake configuration attribute name reported in `/etc/nix-fleet-meta.json`.";
    };

    hostPath = lib.mkOption {
      type = lib.types.str;
      default = "hosts/${cfg.flakeAttr}";
      defaultText = lib.literalExpression ''"hosts/''${config.services.palantir.flakeAttr}"'';
      description = "Repo-relative path inside `jpetrucciani/nix` used by Saruman for per-machine commits behind `main`.";
    };

    deployMode = lib.mkOption {
      type = lib.types.enum [ "self_hms" "jix_fleet" "manual" ];
      default = "self_hms";
      description = "Preferred deploy mode reported to Saruman (`self_hms`, `jix_fleet`, or `manual`).";
    };

    gitRev = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Optional explicit Git commit SHA override (for non-flake builds where `flake` is unavailable).";
    };

    dirty = lib.mkOption {
      type = lib.types.nullOr lib.types.bool;
      default = null;
      description = "Optional dirty working tree override (defaults to `gitRev` `-dirty` suffix or flake cleanliness).";
    };

    builtAt = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Optional build or source timestamp override for `/etc/nix-fleet-meta.json` (defaults to `flake.lastModifiedDate`).";
    };

    extraMeta = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "Extra key-value pairs merged into `/etc/nix-fleet-meta.json` (e.g. `ops_rev`, `hive`, or deploy provenance).";
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = if pkgs.stdenv.hostPlatform.isDarwin then "/private/var/lib/palantir" else "/var/lib/palantir";
      defaultText = lib.literalExpression ''if pkgs.stdenv.hostPlatform.isDarwin then "/private/var/lib/palantir" else "/var/lib/palantir"'';
      description = "Directory for local 1 Hz hourly Parquet ring buffer (48h) and JSONL command audit log.";
    };

    rollupSecs = lib.mkOption {
      type = lib.types.ints.positive;
      default = 15;
      description = "Upstream metric rollup batch interval in seconds.";
    };

    flushSecs = lib.mkOption {
      type = lib.types.ints.positive;
      default = 60;
      description = "Local Parquet ring flush interval in seconds.";
    };

    gpuSecs = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 60;
      description = "NVIDIA GPU polling interval in seconds via `nvidia-smi` (`0` disables periodic GPU polling).";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.path lib.types.str);
      default = null;
      description = "Optional systemd `EnvironmentFile` for runtime overrides (Linux; supports `-/path` optional syntax).";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra CLI arguments passed to `palantir`.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      environment.etc."nix-fleet-meta.json".text = builtins.toJSON (
        cfg.extraMeta
        // {
          inherit rev dirty;
          host = defaultHost;
          flake_attr = cfg.flakeAttr;
          host_path = cfg.hostPath;
          deploy_mode = cfg.deployMode;
          built_at = builtAt;
        }
      );
    }

    (lib.optionalAttrs (options ? systemd) {
      systemd.services.palantir = {
        description = "Palantir Fleet Telemetry & Signed-RPC Agent";
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" "tailscaled.service" ];
        wants = [ "network-online.target" ];
        path =
          [ "/run/wrappers" ]
          ++ (with pkgs; [ coreutils systemd tailscale tmux ])
          ++ lib.optional (hasNvidia && nvidiaPkg != null && (nvidiaPkg ? bin)) nvidiaPkg.bin
          ++ lib.optional (hasPodman && podmanPkg != null) podmanPkg
          ++ lib.optionals (cfg.deployMode == "self_hms") (with pkgs; [ git hms nix openssh ]);
        environment = lib.optionalAttrs (cfg.deployMode == "self_hms") {
          NIX_HOST = cfg.flakeAttr;
          PALANTIR_HMS_BIN = "${pkgs.hms}/bin/hms";
          PALANTIR_HMS_USER = "jacobi";
        };
        serviceConfig = {
          ExecStart = lib.escapeShellArgs args;
          Restart = "always";
          RestartSec = 3;
          StateDirectory = "palantir";
          EnvironmentFile = lib.mkIf (cfg.environmentFile != null) [ cfg.environmentFile ];
          # Allow inspecting user `/tmp/tmux-*` sockets alongside `/run/user/*/tmux-*`.
          PrivateTmp = false;
          NoNewPrivileges = false;
          # Never kill an in-flight `hms` / `switch-to-configuration` child if activation restarts palantir.service.
          KillMode = "process";
        };
      };
    })

    (lib.optionalAttrs (options ? launchd) {
      system.activationScripts.launchd.text = lib.mkBefore ''
        # shellcheck disable=SC2174
        ${pkgs.coreutils}/bin/mkdir -p -m 0750 ${lib.escapeShellArg cfg.dataDir}
      '';

      launchd.daemons.palantir = {
        path = [ pkgs.coreutils config.environment.systemPath ]
          ++ lib.optionals (cfg.deployMode == "self_hms") [ pkgs.hms pkgs.git ];
        command = lib.escapeShellArgs args;
        serviceConfig = {
          Label = "dev.cobi.palantir";
          RunAtLoad = true;
          KeepAlive = true;
          StandardOutPath = "/var/log/palantir.log";
          StandardErrorPath = "/var/log/palantir.err.log";
        } // lib.optionalAttrs (cfg.deployMode == "self_hms") {
          EnvironmentVariables = {
            NIX_HOST = cfg.flakeAttr;
            PALANTIR_HMS_BIN = "${pkgs.hms}/bin/hms";
            PALANTIR_HMS_USER = "jacobi";
          };
        };
      };
    })
  ]);
}
