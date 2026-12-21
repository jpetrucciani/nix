# Installs `tekbox` (with bash/fish/zsh completions and manpage) and optional opt-in applet symlinks or rescue shell wiring.
{ config, lib, pkgs, ... }:
let
  cfg = config.conf.tekbox;
  tekboxExe = lib.getExe cfg.package;

  appletsPkg = pkgs.runCommandLocal "tekbox-applets" { } ''
    mkdir -p "$out/bin"
    available="$(${tekboxExe} --list)"
    for applet in ${lib.escapeShellArgs cfg.applets}; do
      if ! printf '%s\n' "$available" | grep -Fxq -- "$applet"; then
        echo "conf.tekbox.applets: unknown tekbox applet: $applet" >&2
        exit 1
      fi
      ln -s ${lib.escapeShellArg tekboxExe} "$out/bin/$applet"
    done
  '';

  shellPkg = pkgs.writeShellScriptBin "tekbox-sh" ''
    exec ${tekboxExe} sh "$@"
  '';
in
{
  options.conf.tekbox = {
    enable = lib.mkEnableOption "tekbox 130-applet static Unix toolkit and injectable POSIX shell";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.tekbox;
      defaultText = lib.literalExpression "pkgs.tekbox";
      description = "The tekbox package to install (includes shell completions and manpage).";
    };

    applets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "b3sum"
        "base58"
        "chronic"
        "combine"
        "errno"
        "ifne"
        "isutf8"
        "jwt"
        "mispipe"
        "ncdu"
        "pee"
        "serve"
        "sponge"
        "ts"
        "uuid"
      ];
      description = ''
        Opt-in list of tekbox applets to expose as BusyBox-style symlinks on the system PATH.
        Keep this scoped to non-colliding utilities (for example moreutils and diagnostic tools)
        rather than shadowing system GNU coreutils.
      '';
    };

    isolatedBinDir = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Populate `/etc/tekbox/bin` with symlinks for all 130 tekbox applets without adding it to
        the default system PATH (useful for rescue shells or container bind-mounts).
      '';
    };

    registerShell = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Install a `tekbox-sh` wrapper (`exec tekbox sh \"$@\"`) and register it in `environment.shells`.";
    };

    standaloneShell = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Export `TEKBOX_STANDALONE=1` so `tekbox sh` resolves built-in applets ahead of PATH.";
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        environment.systemPackages =
          [ cfg.package ]
          ++ lib.optional (cfg.applets != [ ]) appletsPkg
          ++ lib.optional cfg.registerShell shellPkg;
      }

      (lib.mkIf cfg.isolatedBinDir {
        environment.etc."tekbox/bin".source = "${cfg.package}/libexec/tekbox/bin";
      })

      (lib.mkIf cfg.registerShell {
        environment.shells = [ shellPkg ];
      })

      (lib.mkIf cfg.standaloneShell {
        environment.variables.TEKBOX_STANDALONE = "1";
      })
    ]
  );
}
