{ config, lib, pkgs, ... }:
let
  cfg = config.services.agy-remote;
  common = import ../../agent-remote.nix { inherit config lib pkgs; };
  agy = lib.getExe' cfg.package "agy";
  systemctl = lib.getExe' pkgs.systemd "systemctl";
  unit = common.unit cfg (cfg // {
    workingDirectory = if cfg.workingDirectory == null then common.home cfg else cfg.workingDirectory;
  });
in
{
  options.services.agy-remote = common.options // {
    enable = lib.mkEnableOption "Antigravity CLI Remote Control";
    package = lib.mkPackageOption pkgs "antigravity-cli" { };
    workingDirectory = lib.mkOption {
      type = lib.types.nullOr common.absolutePath;
      default = null;
      description = "Starting directory for the service. Defaults to the account's home.";
    };
    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional arguments passed to agy remote-control serve.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    (common.ownerConfig "agy-remote" cfg)
    {
      systemd.user.services.agy-remote = lib.mkIf (common.validUser cfg) (unit // {
        description = "Antigravity CLI Remote Control";
        enableStrictShellChecks = true;
        serviceConfig = unit.serviceConfig // {
          Type = "exec";
          Restart = "always";
          TimeoutStopSec = "90s";
        };
        script = ''
          # Guard against a leftover imperative unit from `agy remote-control start`;
          # two daemons on the same host cause a WebChannel reconnect loop.
          for legacy in antigravity-cli-daemon.service agy-remote-control.service; do
            state=$(${systemctl} --user is-active "$legacy" 2>/dev/null || true)
            case "$state" in
              active|activating|reloading)
                echo "Imperative Antigravity unit ($legacy) is $state. Run 'agy remote-control stop' first." >&2
                exit 1
                ;;
            esac
          done

          export AGY_CLI_DISABLE_AUTO_UPDATE=1
          exec ${lib.escapeShellArgs ([ agy "remote-control" "serve" ] ++ cfg.extraArgs)}
        '';
      });
    }
  ]);
}
