# Runs the Quartz dual-head multimodal inference server (`quartz serve`) with optional automatic model pulls (`qz pull`).
{ config, lib, pkgs, utils, ... }:
let
  inherit (lib)
    concatLists
    escapeShellArg
    getExe
    hasInfix
    hasPrefix
    literalExpression
    mapAttrsToList
    mkDefault
    mkEnableOption
    mkIf
    mkOption
    optional
    optionalAttrs
    optionals
    ;
  inherit (lib.types)
    attrsOf
    bool
    enum
    ints
    listOf
    nonEmptyStr
    nullOr
    package
    pathWith
    port
    str
    strMatching
    ;

  cfg = config.services.quartz;
  runtimePath = pathWith { absolute = true; inStore = false; };
  stateDir = "/var/lib/${cfg.stateDirectory}";
  cacheDir = "/var/cache/${cfg.cacheDirectory}";

  presets = {
    "4b" = { size = "4b"; quant = "nvfp4"; };
    "4b-nvfp4" = { size = "4b"; quant = "nvfp4"; };
    "4b-int8" = { size = "4b"; quant = "int8"; };
    "4b-q4_0" = { size = "4b"; quant = "q4_0"; };
    "2b" = { size = "2b"; quant = "nvfp4"; };
    "2b-nvfp4" = { size = "2b"; quant = "nvfp4"; };
    "2b-int8" = { size = "2b"; quant = "int8"; };
    "2b-q4_0" = { size = "2b"; quant = "q4_0"; };
  };

  preset = if cfg.modelPreset != null then presets.${cfg.modelPreset} else null;
  presetDir = "${stateDir}/models/quartz-${preset.size}";
  resolvedModelPath =
    if cfg.modelPath != null then
      cfg.modelPath
    else
      "${presetDir}/quartz-${preset.size}-v8-${preset.quant}.safetensors";
  useAutoPull = cfg.modelPath == null && cfg.autoPull;

  bindAddress =
    if hasInfix ":" cfg.address && !(hasPrefix "[" cfg.address) then
      "[${cfg.address}]:${toString cfg.port}"
    else
      "${cfg.address}:${toString cfg.port}";

  sharedEnvironment = {
    HOME = stateDir;
    XDG_CACHE_HOME = cacheDir;
    RUST_LOG = "info";
  } // optionalAttrs (cfg.gpuDevice != null) {
    CUDA_DEVICE_ORDER = "PCI_BUS_ID";
    CUDA_VISIBLE_DEVICES = cfg.gpuDevice;
  } // optionalAttrs cfg.textMoeLora {
    QUARTZ_TEXT_MOE_LORA = "1";
  } // cfg.extraEnvironment;

  commonServiceConfig = {
    User = cfg.user;
    Group = cfg.group;
    StateDirectory = cfg.stateDirectory;
    StateDirectoryMode = "0750";
    CacheDirectory = cfg.cacheDirectory;
    CacheDirectoryMode = "0750";
    WorkingDirectory = stateDir;
    EnvironmentFile = cfg.environmentFiles;
    NoNewPrivileges = true;
    PrivateTmp = true;
    ProtectHome = cfg.user == "quartz";
    ProtectSystem = "strict";
    UMask = "0027";
  };

  serveArgs =
    [ (getExe cfg.package) ]
    ++ optionals (cfg.threads != null) [ "--threads" (toString cfg.threads) ]
    ++ [
      "serve"
      "--model"
      resolvedModelPath
      "--bind"
      bindAddress
      "--backend"
      cfg.backend
    ]
    ++ optionals (cfg.modelId != null) [ "--model-id" cfg.modelId ]
    ++ optionals (cfg.tokenizer != null) [ "--tokenizer" cfg.tokenizer ]
    ++ concatLists (mapAttrsToList (name: path: [ "--lora" "${name}=${path}" ]) cfg.loras)
    ++ optionals (cfg.loraDir != null) [ "--lora-dir" cfg.loraDir ]
    ++ optional (!cfg.autoLoras) "--no-auto-loras"
    ++ optional cfg.allowLocalPaths "--allow-local-paths"
    ++ optionals (cfg.apiKeyFile != null) [ "--api-key-file" cfg.apiKeyFile ]
    ++ optionals (cfg.tier3Url != null) [ "--tier3-url" cfg.tier3Url ]
    ++ optionals (cfg.tier3Model != null) [ "--tier3-model" cfg.tier3Model ]
    ++ optional cfg.allowClientTier3Url "--allow-client-tier3-url"
    ++ cfg.extraArgs;

  pullArgs =
    [
      (getExe cfg.qzPackage)
      "pull"
      cfg.modelPreset
      "--dir"
      presetDir
      "--revision"
      cfg.modelRevision
    ]
    ++ optionals (cfg.modelRepo != null) [ "--repo" cfg.modelRepo ]
    ++ optional (!cfg.autoLoras) "--no-loras";

  externalReadPaths =
    optional (cfg.modelPath != null) cfg.modelPath
    ++ optional (cfg.tokenizer != null) cfg.tokenizer
    ++ optional (cfg.loraDir != null) cfg.loraDir
    ++ optional (cfg.apiKeyFile != null) cfg.apiKeyFile
    ++ builtins.attrValues cfg.loras;
in
{
  options.services.quartz = {
    enable = mkEnableOption "Quartz dual-head multimodal inference server";

    package = mkOption {
      type = package;
      default =
        if cfg.backend == "cpu" || !pkgs.stdenv.hostPlatform.isx86_64 then
          pkgs.quartz
        else
          pkgs.quartz.cuda;
      defaultText = literalExpression ''
        if config.services.quartz.backend == "cpu" || !pkgs.stdenv.hostPlatform.isx86_64 then
          pkgs.quartz
        else
          pkgs.quartz.cuda
      '';
      description = "Quartz server package providing the `quartz` executable.";
    };

    qzPackage = mkOption {
      type = package;
      default = pkgs.qz;
      defaultText = literalExpression "pkgs.qz";
      description = "Quartz CLI package providing `qz` for automatic model pulls.";
    };

    address = mkOption {
      type = nonEmptyStr;
      default = "127.0.0.1";
      description = "HTTP API listen address.";
    };

    port = mkOption {
      type = port;
      default = 8080;
      description = "HTTP API listen port.";
    };

    openFirewall = mkOption {
      type = bool;
      default = false;
      description = "Whether to open the API port in the firewall.";
    };

    backend = mkOption {
      type = enum [ "auto" "cuda" "cpu" ];
      default = "auto";
      description = "Inference backend passed to `quartz serve --backend`.";
    };

    gpuDevice = mkOption {
      type = nullOr nonEmptyStr;
      default = null;
      example = "1";
      description = "Optional CUDA GPU index or UUID passed through `CUDA_VISIBLE_DEVICES`.";
    };

    gpuGroups = mkOption {
      type = listOf nonEmptyStr;
      default = [ "video" "render" ];
      description = "Supplementary groups granting the default `quartz` system user access to GPU device nodes.";
    };

    threads = mkOption {
      type = nullOr ints.positive;
      default = null;
      description = "Optional CPU worker thread count passed via `--threads`.";
    };

    modelPreset = mkOption {
      type = nullOr (enum (builtins.attrNames presets));
      default = "4b-int8";
      example = "4b-q4_0";
      description = ''
        Model preset managed under `/var/lib/<stateDirectory>/models` via `qz pull`.
        Ignored when `modelPath` is set.
      '';
    };

    modelPath = mkOption {
      type = nullOr runtimePath;
      default = null;
      example = "/srv/models/quartz-4b/quartz-4b-v8-int8.safetensors";
      description = ''
        Explicit path to a local Quartz model checkpoint. Setting this overrides
        `modelPreset` and disables automatic model pulling.
      '';
    };

    modelId = mkOption {
      type = nullOr nonEmptyStr;
      default = null;
      description = "Optional model ID advertised on `/health` and `/v1/models`.";
    };

    modelRepo = mkOption {
      type = nullOr nonEmptyStr;
      default = null;
      example = "jacobi/quartz-4b";
      description = "Optional Hugging Face repository override passed to `qz pull --repo`.";
    };

    modelRevision = mkOption {
      type = nonEmptyStr;
      default = "main";
      description = "Hugging Face branch, tag, or commit revision passed to `qz pull --revision`.";
    };

    autoPull = mkOption {
      type = bool;
      default = true;
      description = ''
        Automatically pull the configured `modelPreset` into `/var/lib/<stateDirectory>/models`
        before starting `quartz.service`. Existing non-empty files are skipped.
      '';
    };

    tokenizer = mkOption {
      type = nullOr runtimePath;
      default = null;
      description = "Optional external tokenizer path passed via `--tokenizer`.";
    };

    loras = mkOption {
      type = attrsOf runtimePath;
      default = { };
      example = {
        box_specialist = "/var/lib/quartz/models/quartz-4b/loras/box_specialist.lora.safetensors";
      };
      description = "Explicit zero-drift LoRA sidecars registered via `--lora name=path`.";
    };

    loraDir = mkOption {
      type = nullOr runtimePath;
      default = null;
      description = "Optional directory of `*.lora.safetensors` sidecars passed via `--lora-dir`.";
    };

    autoLoras = mkOption {
      type = bool;
      default = true;
      description = "Whether to pull and auto-load 4B LoRA sidecars from `<model_dir>/loras`.";
    };

    allowLocalPaths = mkOption {
      type = bool;
      default = false;
      description = "Allow HTTP requests to reference server-local media paths (`--allow-local-paths`).";
    };

    apiKeyFile = mkOption {
      type = nullOr runtimePath;
      default = null;
      example = "/run/agenix/quartz-api-key";
      description = "Optional runtime file containing the Bearer API key required on `/v1/*` routes.";
    };

    tier3Url = mkOption {
      type = nullOr nonEmptyStr;
      default = null;
      description = "Optional server-side Tier-3 escalation endpoint URL (`--tier3-url`).";
    };

    tier3Model = mkOption {
      type = nullOr nonEmptyStr;
      default = null;
      description = "Optional server-side Tier-3 model name (`--tier3-model`).";
    };

    allowClientTier3Url = mkOption {
      type = bool;
      default = false;
      description = "Allow clients to supply arbitrary `cascade_tier3_url` endpoints (`--allow-client-tier3-url`).";
    };

    textMoeLora = mkOption {
      type = bool;
      default = false;
      description = "Enable zero-cost Text MoE LoRA routing (`QUARTZ_TEXT_MOE_LORA=1`) on escalated text decisions.";
    };

    user = mkOption {
      type = nonEmptyStr;
      default = "quartz";
      description = "Service user. The module creates the default `quartz` system user.";
    };

    group = mkOption {
      type = nonEmptyStr;
      default = "quartz";
      description = "Service group. The module creates the default `quartz` system group.";
    };

    stateDirectory = mkOption {
      type = strMatching "[A-Za-z0-9][A-Za-z0-9._-]*";
      default = "quartz";
      description = "Directory name under `/var/lib` for Quartz models and persistent state.";
    };

    cacheDirectory = mkOption {
      type = strMatching "[A-Za-z0-9][A-Za-z0-9._-]*";
      default = "quartz";
      description = "Directory name under `/var/cache` for Quartz caches.";
    };

    environmentFiles = mkOption {
      type = listOf runtimePath;
      default = [ ];
      example = [ "/run/agenix/quartz-env" ];
      description = "Runtime environment files for secrets such as `HF_TOKEN` or `QUARTZ_API_KEY`.";
    };

    extraEnvironment = mkOption {
      type = attrsOf str;
      default = { };
      example = {
        QUARTZ_SPEC_MODE = "eagle3_k3";
      };
      description = "Additional non-secret environment variables for Quartz.";
    };

    extraArgs = mkOption {
      type = listOf str;
      default = [ ];
      description = "Additional arguments appended to `quartz serve`.";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.modelPath != null || cfg.modelPreset != null;
        message = "services.quartz requires either `modelPath` or `modelPreset` to be set.";
      }
    ];

    users.users.quartz = mkIf (cfg.user == "quartz") {
      isSystemUser = true;
      inherit (cfg) group;
      home = stateDir;
      extraGroups = cfg.gpuGroups;
    };
    users.groups.quartz = mkIf (cfg.group == "quartz") { };

    networking.firewall.allowedTCPPorts = optional cfg.openFirewall cfg.port;

    systemd.services.quartz-models = mkIf useAutoPull {
      description = "Download Quartz model weights";
      documentation = [ "https://github.com/jpetrucciani/quartz" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      environment = sharedEnvironment;

      serviceConfig = commonServiceConfig // {
        Type = "oneshot";
        ExecStart = utils.escapeSystemdExecArgs pullArgs;
        TimeoutStartSec = "infinity";
      };
    };

    systemd.services.quartz = {
      description = "Quartz dual-head multimodal inference server";
      documentation = [ "https://github.com/jpetrucciani/quartz" ];
      wantedBy = [ "multi-user.target" ];
      wants =
        optional useAutoPull "quartz-models.service"
        ++ optional (cfg.tier3Url != null) "network-online.target";
      requires = optional useAutoPull "quartz-models.service";
      after =
        [ "network.target" ]
        ++ optional useAutoPull "quartz-models.service"
        ++ optional (cfg.tier3Url != null) "network-online.target";
      unitConfig = optionalAttrs (externalReadPaths != [ ]) {
        RequiresMountsFor = map
          (path: lib.replaceStrings [ "%" ] [ "%%" ] (builtins.toJSON path))
          externalReadPaths;
      };
      environment = sharedEnvironment;

      preStart = ''
        if [ ! -r ${escapeShellArg resolvedModelPath} ]; then
          printf 'Cannot read Quartz model at %s\n' ${escapeShellArg resolvedModelPath} >&2
          exit 1
        fi
      '';

      serviceConfig = commonServiceConfig // {
        ExecStart = utils.escapeSystemdExecArgs serveArgs;
        Restart = mkDefault "on-failure";
        RestartSec = mkDefault 10;
        TimeoutStopSec = mkDefault 60;
        LimitMEMLOCK = mkDefault "infinity";
        LimitNOFILE = mkDefault 1048576;
      };
    };
  };
}
