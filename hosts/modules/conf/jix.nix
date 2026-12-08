{ config, lib, options, pkgs, ... }:
let
  cfg = config.conf.jix;
  direnvSnippet = lib.concatStringsSep "\n" (
    lib.optional cfg.overrideDirenv "export JIX_OVERRIDE_DIRENV=1"
    ++ [
      "source ${cfg.package}/share/jix-direnv/direnvrc"
    ]
  );
  jixConfLines = [
    "cache = ${lib.boolToString cfg.enableCache}"
    "l15-cache = ${lib.boolToString cfg.enableL15Cache}"
    "use-daemon = ${lib.boolToString cfg.daemon.enable}"
  ]
  ++ lib.optional (cfg.defaultNixpkgs != null) "default-nixpkgs = ${toString cfg.defaultNixpkgs}"
  ++ lib.optional (cfg.commaFlake != null) "comma-flake = ${cfg.commaFlake}";
  commaPkg = pkgs.runCommandLocal "jix-comma" { } ''
    mkdir -p $out/bin
    ln -s ${cfg.package}/bin/jix $out/bin/,
  '';
  jixdArgs = [
    "${cfg.package}/bin/jix"
    "daemon"
    "start"
    "--foreground"
    "--max-rss-mb"
    (toString cfg.daemon.maxRssMb)
  ]
  ++ lib.optional cfg.daemon.prewarm "--prewarm";
in
{
  options.conf.jix = {
    enable = lib.mkEnableOption "jix fast Nix evaluator, direnv integration, and optional user daemon";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.jix;
      defaultText = lib.literalExpression "pkgs.jix";
      description = "The jix package to install and source direnv hooks from.";
    };

    enableDirenv = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install jix direnvrc (`use jix`) system-wide and via Home Manager `programs.direnv.stdlib`.";
    };

    overrideDirenv = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Export `JIX_OVERRIDE_DIRENV=1` so existing `.envrc` files using `use nix` or `use flake`
        automatically try `jix` first and fall back to upstream `use_nix` / `use_flake` on error.
      '';
    };

    enableCache = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the lock-free L2 evaluation cache by default in `/etc/nix/jix.conf`.";
    };

    enableL15Cache = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the L1.5 immutable `/nix/store/` bytecode and `readDir` cache in `/etc/nix/jix.conf`.";
    };

    defaultNixpkgs = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.path lib.types.str);
      default = null;
      description = "Optional pinned nixpkgs store path written as `default-nixpkgs` in `/etc/nix/jix.conf`.";
    };

    comma = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Install jix's native `,` command symlink (`bin/, -> jix`) system-wide.
        Defaults to `false` to avoid colliding with upstream `comma` if enabled elsewhere.
      '';
    };

    commaFlake = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional flake reference written as `comma-flake` in `/etc/nix/jix.conf` for `,` / `jix ,`.";
    };

    daemon = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Run the per-user resident warm `jixd` evaluator daemon via
          `systemd.user.services.jixd` on NixOS or `launchd.user.agents.jixd` on nix-darwin.
        '';
      };

      prewarm = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Pre-warm `NIX_PATH`'s `nixpkgs` / `default-nixpkgs` when `jixd` starts.";
      };

      maxRssMb = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 2048;
        description = "Automatically recycle `jixd`'s append-only VM arena when RSS exceeds this MiB cap (0 disables).";
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        environment.systemPackages = [ cfg.package ] ++ lib.optional cfg.comma commaPkg;

        environment.etc."nix/jix.conf".text = lib.concatStringsSep "\n" jixConfLines + "\n";
      }

      (lib.mkIf cfg.enableDirenv {
        environment.etc."direnv/lib/zz-jix.sh".text = direnvSnippet + "\n";
      })

      (lib.mkIf (cfg.enableDirenv && cfg.overrideDirenv) {
        environment.variables.JIX_OVERRIDE_DIRENV = "1";
      })

      (lib.optionalAttrs (options ? systemd) (
        lib.mkIf cfg.daemon.enable {
          systemd.user.services.jixd = {
            description = "jix resident warm Nix evaluator daemon";
            wantedBy = [ "default.target" ];
            serviceConfig = {
              ExecStart = lib.concatStringsSep " " jixdArgs;
              Restart = "always";
              RestartSec = 1;
            };
          };
        }
      ))

      (lib.optionalAttrs (options ? launchd) (
        lib.mkIf cfg.daemon.enable {
          launchd.user.agents.jixd = {
            path = [ config.environment.systemPath ];
            command = lib.escapeShellArgs jixdArgs;
            serviceConfig = {
              Label = "dev.cobi.jixd";
              KeepAlive = true;
              RunAtLoad = true;
              ThrottleInterval = 1;
            };
          };
        }
      ))

      (lib.optionalAttrs (options ? home-manager) (
        lib.mkIf cfg.enableDirenv {
          home-manager.sharedModules = [
            {
              programs.direnv.stdlib = lib.mkAfter direnvSnippet;
            }
          ];
        }
      ))
    ]
  );
}
