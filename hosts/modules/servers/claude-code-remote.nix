{ config, lib, pkgs, ... }:
let
  cfg = config.services.claude-code-remote;
  common = import ../../agent-remote.nix { inherit config lib pkgs; };
  inherit (lib) mkOption types;

  instanceOptions = {
    workingDirectory = mkOption {
      type = types.nullOr common.absolutePath;
      default = null;
      example = "/home/alice/projects";
      description = "Existing workspace where Claude starts sessions. Required for each enabled instance.";
    };
    name = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Optional display name passed to Claude Remote Control.";
    };
    spawn = mkOption {
      type = types.enum [ "same-dir" "worktree" "session" ];
      default = "same-dir";
      description = "How Claude starts sessions. Worktree mode requires a Git repository or Claude worktree hooks.";
    };
    capacity = mkOption {
      type = types.ints.positive;
      default = 32;
      description = "Maximum simultaneous sessions. Single-session mode has a fixed capacity of one.";
    };
    extraArgs = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Additional arguments for claude remote-control.";
    };
  };
  validName = name:
    builtins.match "[A-Za-z0-9][A-Za-z0-9_-]*" name != null
    && builtins.stringLength "claude-code-remote-${name}.service" <= 255;
  namedInstances = lib.mapAttrs'
    (name: instance: lib.nameValuePair "claude-code-remote-${name}" (instance // {
      package = if instance.package == null then cfg.package else instance.package;
      environment = cfg.environment // instance.environment;
      environmentFiles = cfg.environmentFiles ++ instance.environmentFiles;
      extraPackages = instance.extraPackages ++ cfg.extraPackages;
    }))
    (lib.filterAttrs (name: _: validName name) cfg.instances);
  instances = namedInstances // lib.optionalAttrs cfg.defaultInstance.enable {
    claude-code-remote = cfg;
  };
  directories = lib.filter (directory: directory != null) (lib.mapAttrsToList (_: instance: instance.workingDirectory) instances);
  mkService = unitName: instance:
    let
      unit = common.unit cfg instance;
      args = [
        (lib.getExe' instance.package "claude")
        "remote-control"
        "--spawn"
        instance.spawn
      ]
      ++ lib.optionals (instance.name != null) [ "--name" instance.name ]
      ++ lib.optionals (instance.spawn != "session") [ "--capacity" (toString instance.capacity) ]
      # Claude otherwise pre-creates one session in the original checkout in worktree mode.
      ++ lib.optional (instance.spawn == "worktree") "--no-create-session-in-dir"
      ++ instance.extraArgs;
    in
    unit // {
      description = "Claude Code Remote Control (${unitName})";
      serviceConfig = unit.serviceConfig // {
        Type = "exec";
        TimeoutStopSec = "90s";
      };
      script = ''
        export DISABLE_AUTOUPDATER=1
        exec ${lib.escapeShellArgs args}
      '';
      enableStrictShellChecks = true;
    };
in
{
  options.services.claude-code-remote = common.options // instanceOptions // {
    enable = lib.mkEnableOption "Claude Code Remote Control";
    package = lib.mkPackageOption pkgs "claude-code" { };
    defaultInstance.enable = lib.mkOption {
      type = types.bool;
      default = true;
      description = "Run claude-code-remote.service using the top-level instance settings.";
    };
    instances = mkOption {
      type = types.attrsOf (types.submodule {
        options = instanceOptions // common.environmentOptions // {
          package = mkOption {
            type = types.nullOr types.package;
            default = null;
            description = "Override the shared Claude Code package for this instance.";
          };
        };
      });
      default = { };
      description = "Additional Claude Remote Control instances keyed by systemd unit suffix.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    (common.ownerConfig "claude-code-remote" cfg)
    {
      assertions = [
        {
          assertion = lib.all validName (builtins.attrNames cfg.instances);
          message = "services.claude-code-remote.instances needs safe systemd unit suffixes starting with a letter or digit.";
        }
        {
          assertion = instances != { };
          message = "services.claude-code-remote must enable at least one instance.";
        }
        {
          assertion = lib.length directories == lib.length (lib.unique directories);
          message = "services.claude-code-remote instances must have distinct working directories.";
        }
      ] ++ lib.mapAttrsToList
        (unitName: instance: {
          assertion = instance.workingDirectory != null;
          message = "${unitName}.service needs an explicit services.claude-code-remote workingDirectory.";
        })
        instances;
      systemd.user.services = lib.mkIf (common.validUser cfg) (lib.mapAttrs mkService
        (lib.filterAttrs (_: instance: instance.workingDirectory != null) instances));
    }
  ]);
}
