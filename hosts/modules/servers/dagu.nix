{ config, lib, pkgs, ... }:
let
  inherit (lib) concatStringsSep escapeShellArg getExe literalExpression mapAttrsToList mkEnableOption mkIf mkOption optional optionalAttrs optionalString recursiveUpdate unique;
  inherit (lib.types) attrs bool either enum listOf nullOr oneOf package path port str submodule attrsOf;

  cfg = config.services.dagu;
  settingsFormat = pkgs.formats.yaml { };

  dagNameValid = name: builtins.match "[A-Za-z0-9][A-Za-z0-9._-]*" name != null;

  renderDagFile =
    name: spec:
    if builtins.isPath spec then
      spec
    else if builtins.isString spec then
      pkgs.writeText "dagu-dag-${name}.yaml" spec
    else
      settingsFormat.generate "dagu-dag-${name}.yaml" spec;

  renderedDags = lib.mapAttrs renderDagFile cfg.dags;

  generatedSettings = recursiveUpdate
    (
      {
        inherit (cfg) host;
        inherit (cfg) port;
        default_shell = cfg.defaultShell;
        check_updates = false;
        allow_web_upgrade = false;

        auth = {
          mode = cfg.auth.mode;
        };

        coordinator = {
          enabled = cfg.coordinator.enable;
          host = cfg.coordinator.host;
          port = cfg.coordinator.port;
        } // optionalAttrs (cfg.coordinator.advertise != null) {
          advertise = cfg.coordinator.advertise;
        };

        paths = {
          dags_dir = toString cfg.dagsDir;
          data_dir = "${toString cfg.dataDir}/data";
          log_dir = toString cfg.logDir;
          executable = getExe cfg.package;
        };
      }
      // optionalAttrs (cfg.publicUrl != null) {
        public_url = cfg.publicUrl;
      }
      // optionalAttrs (cfg.basePath != null) {
        base_path = cfg.basePath;
      }
      // optionalAttrs (cfg.timezone != null) {
        tz = cfg.timezone;
      }
      // optionalAttrs (cfg.dags != { }) {
        dag_discovery = {
          symlinks = true;
        };
      }
    )
    cfg.settings;

  configFile =
    if cfg.configFile != null then
      cfg.configFile
    else
      settingsFormat.generate "dagu.yaml" generatedSettings;

  execArgs = [
    (getExe cfg.package)
    cfg.mode
    "--config"
    (toString configFile)
  ] ++ cfg.extraArgs;

  isSubpath = parent: child: child == parent || lib.hasPrefix "${parent}/" child;

  readWritePaths = unique (
    [ (toString cfg.dataDir) ]
    ++ optional (!(isSubpath (toString cfg.dataDir) (toString cfg.dagsDir))) (toString cfg.dagsDir)
    ++ optional (!(isSubpath (toString cfg.dataDir) (toString cfg.logDir))) (toString cfg.logDir)
    ++ map toString cfg.extraReadWritePaths
  );

  linkDagCommands = concatStringsSep "\n" (
    mapAttrsToList
      (name: file: ''
        ln -sfn ${escapeShellArg (toString file)} ${escapeShellArg "${toString cfg.dagsDir}/${name}.yaml"}
      '')
      renderedDags
  );
in
{
  options.services.dagu = {
    enable = mkEnableOption "Dagu workflow engine";

    package = mkOption {
      type = package;
      default = pkgs.dagu;
      defaultText = literalExpression "pkgs.dagu";
      description = "Dagu package to use.";
    };

    mode = mkOption {
      type = enum [
        "start-all"
        "server"
        "scheduler"
        "coordinator"
        "worker"
      ];
      default = "start-all";
      description = ''
        Dagu daemon subcommand to run. `start-all` runs the web UI server,
        scheduler, and (unless disabled) the gRPC coordinator in a single
        process.
      '';
    };

    user = mkOption {
      type = str;
      default = "dagu";
      description = "User account under which Dagu runs.";
    };

    group = mkOption {
      type = str;
      default = "dagu";
      description = "Group under which Dagu runs.";
    };

    supplementaryGroups = mkOption {
      type = listOf str;
      default = [ ];
      description = "Supplementary groups for the Dagu service user (for example `docker` or `podman`).";
    };

    dataDir = mkOption {
      type = path;
      default = "/var/lib/dagu";
      description = "Dagu home and state directory (`DAGU_HOME`).";
    };

    dagsDir = mkOption {
      type = path;
      default = "${toString cfg.dataDir}/dags";
      defaultText = literalExpression ''"''${toString config.services.dagu.dataDir}/dags"'';
      description = "Directory containing DAG YAML definitions.";
    };

    logDir = mkOption {
      type = path;
      default = "${toString cfg.dataDir}/logs";
      defaultText = literalExpression ''"''${toString config.services.dagu.dataDir}/logs"'';
      description = "Directory where Dagu stores DAG execution and admin logs.";
    };

    host = mkOption {
      type = str;
      default = "127.0.0.1";
      description = "Address the Dagu web UI server listens on.";
    };

    port = mkOption {
      type = port;
      default = 8080;
      description = "Port the Dagu web UI server listens on.";
    };

    publicUrl = mkOption {
      type = nullOr str;
      default = null;
      description = "External public URL for Dagu links, callbacks, and redirects.";
      example = "https://dagu.example.com";
    };

    basePath = mkOption {
      type = nullOr str;
      default = null;
      description = "URL subpath prefix when serving Dagu behind a reverse proxy.";
      example = "/dagu";
    };

    timezone = mkOption {
      type = nullOr str;
      default = null;
      description = "IANA timezone used by Dagu schedules and the UI. Null uses the system timezone.";
      example = "America/New_York";
    };

    auth = {
      mode = mkOption {
        type = enum [
          "builtin"
          "basic"
          "none"
        ];
        default = "builtin";
        description = ''
          Authentication mode for the Dagu web UI and API. `builtin` enables
          user accounts, RBAC, and optional OIDC/proxy login via `settings.auth`.
        '';
      };
    };

    coordinator = mkOption {
      type = submodule {
        options = {
          enable = mkOption {
            type = bool;
            default = true;
            description = "Enable the embedded gRPC coordinator when running in `start-all` mode.";
          };

          host = mkOption {
            type = str;
            default = "127.0.0.1";
            description = "Address the coordinator gRPC server binds to.";
          };

          port = mkOption {
            type = port;
            default = 50055;
            description = "Port the coordinator gRPC server listens on.";
          };

          advertise = mkOption {
            type = nullOr str;
            default = null;
            description = "Address advertised by the coordinator in the service registry.";
            example = "dagu-coordinator.internal";
          };

          openFirewall = mkEnableOption "firewall rule for the Dagu coordinator gRPC listener";
        };
      };
      default = { };
      description = "Coordinator gRPC service configuration.";
    };

    defaultShell = mkOption {
      type = str;
      default = "${pkgs.bash}/bin/bash";
      defaultText = literalExpression ''"''${pkgs.bash}/bin/bash"'';
      description = "Default shell used when executing DAG steps.";
    };

    dags = mkOption {
      type = attrsOf (oneOf [ path str settingsFormat.type ]);
      default = { };
      description = ''
        Declarative DAG definitions symlinked into `dagsDir` as `<name>.yaml`
        before service startup. Each value may be a path to a YAML file, a raw
        YAML string, or a Nix attribute set rendered to YAML. When non-empty,
        `dag_discovery.symlinks` defaults to `true`.
      '';
      example = literalExpression ''
        {
          hello = {
            description = "Hourly health ping";
            schedule = "0 * * * *";
            steps = [
              {
                name = "greet";
                command = "echo hello from dagu";
              }
            ];
          };
        }
      '';
    };

    configFile = mkOption {
      type = nullOr path;
      default = null;
      description = ''
        Path to an existing Dagu YAML config file. When set, generated settings
        and `services.dagu.settings` are ignored.
      '';
      example = "/etc/dagu/config.yaml";
    };

    settings = mkOption {
      inherit (settingsFormat) type;
      default = { };
      description = ''
        Raw Dagu YAML settings recursively merged over this module's generated
        config. Use `*_file` fields or `environmentFiles` for secrets instead
        of putting secret material into the Nix store.
      '';
      example = literalExpression ''
        {
          ui = {
            navbar_title = "Homelab Dagu";
          };
          auth.builtin = {
            token.secret_file = "/run/agenix/dagu-jwt-secret";
            initial_admin = {
              username = "admin";
              password_file = "/run/agenix/dagu-admin-password";
            };
          };
        }
      '';
    };

    openFirewall = mkEnableOption "firewall rule for the Dagu web UI HTTP listener";

    extraPackages = mkOption {
      type = listOf package;
      default = with pkgs; [
        bash
        coreutils
        curl
        jq
      ];
      defaultText = literalExpression "with pkgs; [ bash coreutils curl jq ]";
      description = "Packages added to the Dagu service PATH for executing DAG steps.";
    };

    environment = mkOption {
      type = attrsOf str;
      default = { };
      description = "Extra non-secret environment variables for `dagu.service`.";
    };

    environmentFiles = mkOption {
      type = listOf (either path str);
      default = [ ];
      description = ''
        systemd `EnvironmentFile` paths for secrets and runtime overrides.
        Prefix a path with `-` (for example `-/etc/default/dagu`) to make a
        missing file non-fatal.
      '';
      example = [ "/run/agenix/dagu.env" ];
    };

    extraArgs = mkOption {
      type = listOf str;
      default = [ ];
      description = "Additional command-line arguments passed to `dagu`.";
    };

    extraReadWritePaths = mkOption {
      type = listOf path;
      default = [ ];
      description = "Additional paths Dagu may write to under the systemd sandbox.";
    };

    serviceConfig = mkOption {
      type = attrs;
      default = { };
      description = "Extra systemd `serviceConfig` overrides for `dagu.service`.";
      example = literalExpression ''
        {
          ProtectHome = false;
        }
      '';
    };
  };

  config = mkIf cfg.enable {
    assertions = mapAttrsToList
      (name: _: {
        assertion = dagNameValid name;
        message = "services.dagu.dags.${name}: DAG name must match [A-Za-z0-9][A-Za-z0-9._-]* (no slashes or path traversal).";
      })
      cfg.dags;

    users.users = optionalAttrs (cfg.user != "root") {
      ${cfg.user} = {
        inherit (cfg) group supplementaryGroups;
        home = cfg.dataDir;
        createHome = true;
        isSystemUser = true;
      };
    };
    users.groups = optionalAttrs (cfg.group != "root") {
      ${cfg.group} = { };
    };

    systemd.tmpfiles.rules = [
      "d ${toString cfg.dataDir} 0750 ${cfg.user} ${cfg.group} -"
      "d ${toString cfg.dataDir}/data 0750 ${cfg.user} ${cfg.group} -"
      "d ${toString cfg.dagsDir} 0750 ${cfg.user} ${cfg.group} -"
      "d ${toString cfg.logDir} 0750 ${cfg.user} ${cfg.group} -"
    ];

    systemd.services.dagu = {
      description = "Dagu workflow engine";
      documentation = [ "https://github.com/dagucloud/dagu" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];
      path = [ cfg.package ] ++ cfg.extraPackages;

      environment = {
        HOME = toString cfg.dataDir;
        DAGU_HOME = toString cfg.dataDir;
      } // cfg.environment;

      preStart = ''
        mkdir -p ${escapeShellArg (toString cfg.dataDir)} \
          ${escapeShellArg "${toString cfg.dataDir}/data"} \
          ${escapeShellArg (toString cfg.dagsDir)} \
          ${escapeShellArg (toString cfg.logDir)}
        ${optionalString (cfg.dags != { }) linkDagCommands}
      '';

      serviceConfig = {
        Type = "simple";
        User = cfg.user;
        Group = cfg.group;
        WorkingDirectory = toString cfg.dataDir;
        ExecStart = lib.escapeShellArgs execArgs;
        KillMode = "process";
        Restart = "on-failure";
        RestartSec = 5;
        TimeoutStopSec = 120;

        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectSystem = "strict";
        ReadWritePaths = readWritePaths;
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";

        StandardOutput = "journal";
        StandardError = "journal";
      } // optionalAttrs (toString cfg.dataDir == "/var/lib/dagu") {
        StateDirectory = "dagu";
        StateDirectoryMode = "0750";
      } // optionalAttrs (toString cfg.logDir == "/var/log/dagu") {
        LogsDirectory = "dagu";
        LogsDirectoryMode = "0750";
      } // optionalAttrs (cfg.environmentFiles != [ ]) {
        EnvironmentFile = map toString cfg.environmentFiles;
      } // cfg.serviceConfig;
    };

    networking.firewall = mkIf (cfg.openFirewall || (cfg.coordinator.enable && cfg.coordinator.openFirewall)) {
      allowedTCPPorts =
        optional cfg.openFirewall cfg.port
        ++ optional (cfg.coordinator.enable && cfg.coordinator.openFirewall) cfg.coordinator.port;
    };
  };
}
