# This overlay provides more packages and scripts for use in my setup. This is also used in my repo's modified comma, exposing the binaries and scripts in this overlay directly through comma.
final: prev:
let
  inherit (final) coreutils diffutils git nix machines pog;
  jix =
    if (final ? jix-static) && final.lib.meta.availableOn final.stdenv.hostPlatform final.jix-static
    then final.jix-static
    else final.jix;
  inherit (final.lib) listToAttrs;

  bootOnlyFlag = {
    name = "boot-only";
    short = "";
    bool = true;
    envVar = "POG_BOOT_ONLY";
    description = "on NixOS, install for next boot instead of switching immediately";
  };

  commonFlags = [
    {
      name = "build";
      short = "b";
      bool = true;
      description = "build the system configuration and print its store path without activating";
    }
    {
      name = "diff";
      short = "d";
      bool = true;
      description = "build and show closure and activation changes without applying";
    }
    {
      name = "switch";
      short = "s";
      bool = true;
      description = "build, diff, update profile, and activate the configuration (default)";
    }
    {
      name = "tui";
      short = "t";
      bool = true;
      description = "open jix diff-closures --tui after building (implies --diff)";
    }
    {
      name = "force";
      short = "f";
      bool = true;
      envVar = "POG_FORCE";
      description = "force activation even when the system closure is unchanged";
    }
    {
      name = "use-nix";
      short = "";
      bool = true;
      envVar = "HMS_USE_NIX";
      description = "build with nix instead of jix";
    }
  ];

  nixosFlags = commonFlags ++ [ bootOnlyFlag ];

  hmsFlags = (if final.stdenv.hostPlatform.isDarwin then commonFlags else nixosFlags) ++ [
    {
      name = "host";
      short = "H";
      description = "target host name (defaults to machine-name)";
    }
    {
      name = "pull";
      short = "p";
      bool = true;
      description = "pull origin main before building (default for switch)";
    }
    {
      name = "no-pull";
      short = "";
      bool = true;
      description = "skip pulling origin main before building";
    }
  ];

  resolveAction = h: ''
    action=""
    set_action() {
      if [ -n "$action" ] && [ "$action" != "$1" ]; then
        die "conflicting actions: '$action' and '$1'" 2
      fi
      action="$1"
    }
    if ${h.flag "build"}; then
      set_action build
    fi
    if ${h.flag "diff"}; then
      set_action diff
    fi
    if ${h.flag "switch"}; then
      set_action switch
    fi
    if [ "$#" -gt 1 ]; then
      die "unexpected extra arguments: $*" 2
    fi
    if [ "$#" -eq 1 ]; then
      case "$1" in
        build | diff | switch)
          set_action "$1"
          ;;
        *)
          die "unknown action: $1 (expected build, diff, or switch)" 2
          ;;
      esac
    fi
    if [ -z "$action" ]; then
      if ${h.flag "tui"}; then
        action="diff"
      else
        action="switch"
      fi
    fi
  '';

  nbuildFn = h: ''
    nbuild() {
      if ${h.flag "use_nix"}; then
        ${nix}/bin/nix build --no-link --print-out-paths --extra-experimental-features nix-command --extra-experimental-features flakes "$@"
      else
        ${jix}/bin/jix build --no-link --print-out-paths --cache "$@"
      fi
    }
  '';

  nixosBody = h: hostExpr: ''
    ${nbuildFn h}
    current=/run/current-system
    target_host=${hostExpr}
    toplevel="$(nbuild "$HOME/cfg#nixosConfigurations.$target_host.config.system.build.toplevel")"

    if [[ "$action" == "build" ]]; then
      printf '%s\n' "$toplevel"
      exit 0
    fi

    if [[ "$action" == "diff" ]]; then
      if ${h.flag "tui"}; then
        exec ${jix}/bin/jix diff-closures --tui "$current" "$toplevel"
      fi
      printf 'System closure changes:\n'
      ${jix}/bin/jix diff-closures "$current" "$toplevel"
      printf '\nSystemd activation plan:\n'
      sudo "$toplevel"/bin/switch-to-configuration dry-activate
      exit 0
    fi

    switch_action=switch
    if ${h.flag "boot_only"}; then
      switch_action=boot
    fi
    if [[ $(${coreutils}/bin/realpath "$current") != "$toplevel" ]] || ${h.flag "force"}; then
      ${jix}/bin/jix diff-closures "$current" "$toplevel"
      sudo ${nix}/bin/nix-env -p /nix/var/nix/profiles/system --set "$toplevel"
      sudo "$toplevel"/bin/switch-to-configuration "$switch_action"
    fi
  '';

  darwinBody = h: hostExpr: ''
    ${nbuildFn h}
    profile=/nix/var/nix/profiles/system
    target_host=${hostExpr}
    toplevel="$(nbuild "$HOME/cfg#darwinConfigurations.$target_host.system")"

    if [[ "$action" == "build" ]]; then
      printf '%s\n' "$toplevel"
      exit 0
    fi

    if [[ "$action" == "diff" ]]; then
      if ${h.flag "tui"}; then
        exec ${jix}/bin/jix diff-closures --tui "$profile" "$toplevel"
      fi
      printf 'System closure changes:\n'
      ${jix}/bin/jix diff-closures "$profile" "$toplevel"

      printf '\nLaunchd service definition changes:\n'
      launchd_changed=0
      for relative_path in Library/LaunchAgents Library/LaunchDaemons user/Library/LaunchAgents; do
        diff_status=0
        ${diffutils}/bin/diff --brief --new-file --recursive \
          "$profile/$relative_path" "$toplevel/$relative_path" || diff_status=$?
        if [[ "$diff_status" -gt 1 ]]; then
          exit "$diff_status"
        fi
        if [[ "$diff_status" -eq 1 ]]; then
          launchd_changed=1
        fi
      done
      if [[ "$launchd_changed" -eq 0 ]]; then
        printf 'No launchd service definition changes.\n'
      fi
      exit 0
    fi

    if [[ $(${coreutils}/bin/realpath "$profile") != "$toplevel" ]] || ${h.flag "force"}; then
      ${jix}/bin/jix diff-closures "$profile" "$toplevel"
      sudo -H ${nix}/bin/nix-env -p "$profile" --set "$toplevel"
      sudo "$toplevel"/activate
    fi
  '';

  mkSwitch = flags: bodyFn: host: pog {
    name = "switch";
    description = "build, diff, or switch the ${host} system configuration";
    arguments = [{ name = "action"; }];
    argumentCompletion = ''printf '%s\n' build diff switch'';
    strict = true;
    inherit flags;
    exclusiveFlags = [ [ "build" "diff" "switch" ] ];
    script = h: ''
      ${resolveAction h}
      ${bodyFn h ''"${host}"''}
    '';
  };

  _nixos-switch = mkSwitch nixosFlags nixosBody;
  _darwin-switch = mkSwitch commonFlags darwinBody;

  hmsBody = h:
    if final.stdenv.hostPlatform.isDarwin
    then darwinBody h ''"''${host:-$(machine-name)}"''
    else nixosBody h ''"''${host:-$(machine-name)}"'';
in
{
  hmx = (listToAttrs (map (name: { inherit name; value = _nixos-switch name; }) machines.nixos)) //
    (listToAttrs (map (name: { inherit name; value = _darwin-switch name; }) machines.darwin));
  hms = pog {
    name = "hms";
    description = "build, diff, or switch the current machine from ~/cfg";
    arguments = [{ name = "action"; }];
    argumentCompletion = ''printf '%s\n' build diff switch'';
    strict = true;
    flags = hmsFlags;
    exclusiveFlags = [
      [ "build" "diff" "switch" ]
      [ "pull" "no-pull" ]
    ];
    script = h: ''
      ${resolveAction h}

      if ${h.flag "pull"} || { ! ${h.flag "no_pull"} && [[ "$action" == "switch" ]]; }; then
        ${git}/bin/git -C "$HOME/cfg" pull origin main
      fi

      ${hmsBody h}
    '';
  };
}
