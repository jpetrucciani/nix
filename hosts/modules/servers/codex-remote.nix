{ config, lib, pkgs, ... }:
let
  cfg = config.services.codex-remote;
  common = import ../../agent-remote.nix { inherit config lib pkgs; };
  codex = lib.getExe' cfg.package "codex";
  jq = lib.getExe pkgs.jq;
  unit = common.unit cfg (cfg // {
    workingDirectory = if cfg.workingDirectory == null then common.home cfg else cfg.workingDirectory;
  });
in
{
  options.services.codex-remote = common.options // {
    enable = lib.mkEnableOption "Codex Remote Control";
    package = lib.mkPackageOption pkgs "codex-latest" { };
    workingDirectory = lib.mkOption {
      type = lib.types.nullOr common.absolutePath;
      default = null;
      description = "Starting directory for the service. Defaults to the account's home.";
    };
    codeHome = lib.mkOption {
      type = lib.types.nullOr common.absolutePath;
      default = null;
      description = "Codex state directory override. Otherwise uses CODEX_HOME from the service environment or ~/.codex.";
    };
    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional feature overrides for codex app-server daemon start.";
    };
    autoUpdate = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Upstream daemon auto-updates. Must be false for a Nix-managed daemon.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    (common.ownerConfig "codex-remote" cfg)
    {
      assertions = [
        {
          assertion = cfg.package.nixManagedDaemon or false;
          message = "services.codex-remote.package must use the Nix-managed daemon patch from codex-latest.";
        }
        {
          assertion = !cfg.autoUpdate;
          message = "services.codex-remote.autoUpdate must be false. Update the daemon through Nix.";
        }
      ];
      systemd.user.services.codex-remote = lib.mkIf (common.validUser cfg) (unit // {
        description = "Codex Remote Control";
        enableStrictShellChecks = true;
        serviceConfig = unit.serviceConfig // {
          Type = "forking";
          RuntimeDirectory = "codex-remote";
          RuntimeDirectoryMode = "0700";
          PIDFile = "%t/codex-remote/main.pid";
          Restart = "always";
          TimeoutStopSec = "315s";
        };
        script = ''
          ${lib.optionalString (cfg.codeHome != null) "export CODEX_HOME=${lib.escapeShellArg cfg.codeHome}"}
          export CODEX_HOME="''${CODEX_HOME:-$HOME/.codex}"
          if [[ "$CODEX_HOME" != /* ]]; then
            echo 'CODEX_HOME must be an absolute path.' >&2
            exit 1
          fi

          # Use the native operation lock while editing the two daemon settings.
          state="$CODEX_HOME/app-server-daemon"
          (
            umask 077
            mkdir -p -- "$state"
            exec 9>>"$state/daemon.lock"
            ${lib.getExe' pkgs.util-linux "flock"} -w 30 9
            if ${codex} app-server daemon version >/dev/null 2>&1; then
              echo 'A Codex daemon is already running. Stop it manually when its sessions are idle.' >&2
              exit 1
            fi
            settings="$state/settings.json"
            temporary=$(mktemp "$state/.settings.XXXXXX")
            trap 'if [[ -e "$temporary" ]]; then rm -- "$temporary"; fi' EXIT
            if [[ -e "$settings" ]]; then
              cat -- "$settings"
            else
              printf '{}\n'
            fi | ${jq} -es '
              if length != 1 or (.[0] | type) != "object" then error("invalid daemon settings") else .[0] end
              | if has("updater") and (.updater | type) != "object" then error("invalid updater settings") else . end
              | .remoteControlEnabled = true
              | .updater.autoUpdateEnabled = false
            ' > "$temporary"
            if ! ${pkgs.diffutils}/bin/cmp -s -- "$temporary" "$settings"; then
              mv -T -- "$temporary" "$settings"
            fi
          )

          started=$(${lib.escapeShellArgs ([ codex "app-server" "daemon" "start" ] ++ cfg.extraArgs)})
          if ! pid=$(${jq} -er --arg exe ${lib.escapeShellArg codex} '
            select(.status == "started" and .backend == "pid" and .managedCodexPath == $exe
              and .appServerVersion != null and .managedCodexVersion == .appServerVersion)
            | .pid | select(type == "number" and . > 1 and floor == .)
          ' <<< "$started") || ! ${pkgs.diffutils}/bin/cmp -s "/proc/$pid/cgroup" /proc/self/cgroup; then
            echo 'Codex did not start a new daemon in this service using the configured package.' >&2
            exit 1
          fi
          printf '%s\n' "$pid" > "$RUNTIME_DIRECTORY/main.pid"
        '';
      });
    }
  ]);
}
