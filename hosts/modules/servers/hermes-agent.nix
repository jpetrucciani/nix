{ config
, lib
, pkgs
, ...
}:
let
  inherit (lib) concatStringsSep filterAttrs flatten literalExpression mapAttrs' mapAttrsToList mkEnableOption mkIf mkOption nameValuePair optional optionalAttrs optionals unique;
  inherit (lib.types) attrsOf bool int lines listOf nullOr package path str submodule;

  cfg = config.services.hermes-agent;
  yamlFormat = pkgs.formats.yaml { };

  mountType = submodule {
    options = {
      source = mkOption {
        type = str;
        description = "Absolute host path to mount into the Hermes container.";
        example = "/srv/projects/example";
      };

      readOnly = mkOption {
        type = bool;
        default = true;
        description = "Whether the mount is read-only inside the container.";
      };
    };
  };

  instanceType = submodule (
    { name, ... }:
    {
      config.shellAliases = lib.mapAttrs (_: lib.mkDefault) {
        l = "ls -CF";
        la = "ls -A";
        ll = "ls -alh";
        ".." = "cd ..";
        "..." = "cd ../..";
      };

      options = {
        enable = mkOption {
          type = bool;
          default = true;
          description = "Whether to run this Hermes agent instance.";
        };

        enableNix = mkEnableOption ''
          host Nix daemon access, including the host Nix client, read-only store
          and socket mounts, Nix environment, flake registry, and service ordering
        '';

        package = mkOption {
          type = package;
          default = cfg.package;
          defaultText = literalExpression "config.services.hermes-agent.package";
          description = "Hermes Agent package to include in the container image.";
        };

        user = mkOption {
          type = str;
          default = "hermes-${name}";
          description = ''
            Host system user that owns this instance's state and runs its
            rootless Podman container.
          '';
        };

        group = mkOption {
          type = str;
          default = "hermes-${name}";
          description = "Host system group for this Hermes instance.";
        };

        uid = mkOption {
          type = int;
          description = ''
            Static host UID for the rootless Podman user. This must be unique
            and remain stable so Podman runtime paths and state ownership do not
            change across rebuilds.
          '';
          example = 32001;
        };

        supplementaryGroups = mkOption {
          type = listOf str;
          default = [ ];
          description = ''
            Additional host groups for access to bind-mounted paths. Host DAC
            permissions still apply even when a mount is writable.
          '';
        };

        stateDir = mkOption {
          type = str;
          default = "/var/lib/hermes-agent/${name}";
          description = ''
            Host directory containing the instance's Hermes state and isolated
            CLI home.
          '';
        };

        podmanHome = mkOption {
          type = str;
          default = "/var/lib/hermes-agent/${name}/podman";
          description = ''
            Home directory for the rootless Podman user. Podman's image and
            container storage lives below this directory.
          '';
        };

        command = mkOption {
          type = listOf str;
          default = [
            "gateway"
            "run"
          ];
          description = "Arguments passed to the hermes entrypoint.";
        };

        packages = mkOption {
          type = listOf package;
          default = [ ];
          description = ''
            Additional CLI and MCP packages available on PATH inside this
            instance only.
          '';
          example = literalExpression ''
            with pkgs; [
              gh
              jq
            ]
          '';
        };

        shellAliases = mkOption {
          type = attrsOf str;
          default = { };
          description = ''
            Bash aliases available in interactive shells and Hermes terminal
            commands. Individual aliases can be overridden per instance.
          '';
          example = { nlist = "nix profile list"; };
        };

        shellInit = mkOption {
          type = lines;
          default = "";
          description = ''
            Additional Bash initialization for interactive shells and Hermes
            terminal commands. Keep this silent and store no secrets here.
          '';
        };

        settings = mkOption {
          inherit (yamlFormat) type;
          default = { };
          description = ''
            Non-secret Hermes settings rendered as the immutable managed scope
            at /etc/hermes/config.yaml. These values override mutable settings
            in the instance's Hermes home.
          '';
          example = literalExpression ''
            {
              model.default = "anthropic/claude-sonnet-4";
              terminal = {
                backend = "local";
                cwd = "/workspace";
              };
              tool_loop_guardrails.hard_stop_enabled = true;
            }
          '';
        };

        environment = mkOption {
          type = attrsOf str;
          default = { };
          description = ''
            Non-secret environment variables for the container. Use
            environmentFiles for API keys and tokens because these values are
            written to the Nix store.
          '';
        };

        environmentFiles = mkOption {
          type = listOf path;
          default = [ ];
          description = ''
            Runtime environment files containing API keys, MCP credentials, and
            other secrets. The rootless Podman user must be able to read them.
          '';
          example = literalExpression ''
            [ config.age.secrets.hermes-coder-env.path ]
          '';
        };

        mounts = mkOption {
          type = attrsOf mountType;
          default = { };
          description = ''
            Explicit host bind mounts keyed by their absolute path inside the
            container. Mounts are read-only unless readOnly is set to false.
          '';
          example = literalExpression ''
            {
              "/workspace/cfg" = {
                source = "/home/jacobi/cfg";
                readOnly = false;
              };
              "/var/lib/hermes/home/.ssh/id_ed25519" = {
                source = config.age.secrets.hermes-coder-ssh.path;
              };
            }
          '';
        };

        writeSafeRoots = mkOption {
          type = nullOr (listOf str);
          default = null;
          description = ''
            Paths supplied to HERMES_WRITE_SAFE_ROOT. The default permits the
            Hermes state directory and every writable mount. Set this to an
            empty list to leave HERMES_WRITE_SAFE_ROOT unset.
          '';
        };

        ports = mkOption {
          type = listOf str;
          default = [ ];
          description = ''
            Podman port mappings. Bind to 127.0.0.1 explicitly when a port
            should not be reachable from the network.
          '';
          example = [ "127.0.0.1:8642:8642" ];
        };

        network = mkOption {
          type = nullOr str;
          default = null;
          description = ''
            Podman network for the instance. Null uses Podman's rootless
            default; use "none" for an air-gapped agent.
          '';
        };

        cpus = mkOption {
          type = nullOr str;
          default = null;
          description = "CPU limit passed to Podman, for example \"2\" or \"1.5\".";
        };

        memory = mkOption {
          type = nullOr str;
          default = null;
          description = "Memory limit passed to Podman, for example \"4g\".";
        };

        pidsLimit = mkOption {
          type = int;
          default = 512;
          description = "Maximum number of processes in the container.";
        };

        readOnlyRootFilesystem = mkOption {
          type = bool;
          default = true;
          description = "Whether to make the container root filesystem read-only.";
        };

        extraOptions = mkOption {
          type = listOf str;
          default = [ ];
          description = ''
            Additional podman run options. Options such as --privileged,
            additional capabilities, or host namespace sharing weaken the
            sandbox.
          '';
        };

        autoStart = mkOption {
          type = bool;
          default = true;
          description = "Whether to start the instance automatically at boot.";
        };
      };
    }
  );

  enabledInstances = filterAttrs (_: instance: instance.enable) cfg.instances;

  flakeRegistry = pkgs.writeText "hermes-agent-registry.json" (builtins.toJSON {
    version = 2;
    flakes = [
      {
        exact = true;
        from = { type = "indirect"; id = "nixpkgs"; };
        to = { type = "path"; path = toString pkgs.path; };
      }
    ] ++ mapAttrsToList (_: registry: { inherit (registry) from to exact; }) config.nix.registry;
  });

  instancePaths = instance: {
    hermes = "${instance.stateDir}/hermes";
    home = "${instance.stateDir}/hermes/home";
  };

  basePackages = instance: with pkgs; [
    instance.package
    bashInteractive
    cacert
    coreutils
    findutils
    gawk
    gnugrep
    gnused
  ] ++ optional instance.enableNix config.nix.package ++ instance.packages;

  containerPath = instance:
    "/var/lib/hermes/home/.local/bin:/var/lib/hermes/home/.nix-profile/bin:/var/lib/hermes/home/.local/state/nix/profile/bin:${lib.makeBinPath (basePackages instance)}";

  mkBashrc = instance: pkgs.writeTextDir "etc/bashrc" ''
    for hermes_bin_dir in "''${XDG_STATE_HOME:-$HOME/.local/state}/nix/profile/bin" "$HOME/.nix-profile/bin" "$HOME/.local/bin"; do
      case ":$PATH:" in
        *":$hermes_bin_dir:"*) ;;
        *) PATH="$hermes_bin_dir:$PATH" ;;
      esac
    done
    unset hermes_bin_dir
    export PATH

    shopt -s expand_aliases
    ${concatStringsSep "\n" (mapAttrsToList (alias: command: "alias ${lib.escapeShellArg "${alias}=${command}"}") instance.shellAliases)}
    ${instance.shellInit}
  '';

  mkImage = name: instance:
    let
      packages = basePackages instance;
      root = pkgs.buildEnv {
        name = "hermes-agent-${name}-root";
        paths = packages;
        pathsToLink = [ "/bin" ];
        ignoreCollisions = true;
      };
    in
    pkgs.dockerTools.streamLayeredImage {
      name = "localhost/hermes-agent-${name}";
      tag = "nixos";
      # When enableNix is true, /nix/store is bind-mounted read-only from the host; customisationLayer and conf keep host GC roots.
      includeStorePaths = !instance.enableNix;
      contents = [ root (mkBashrc instance) ];
      fakeRootCommands = ''
        mkdir -p etc${lib.optionalString instance.enableNix " nix/store nix/var/nix/daemon-socket"} tmp usr/bin var/lib/hermes/home var/tmp
        chmod 1777 tmp var/tmp
        printf '%s\n' 'root:x:0:0:Hermes Agent:/var/lib/hermes/home:/bin/bash' > etc/passwd
        printf '%s\n' 'root:x:0:' > etc/group
        ln -s ${pkgs.coreutils}/bin/env usr/bin/env
        # Non-interactive Bash reads BASH_ENV; login shells need /etc/profile.
        printf '%s\n' 'case $- in *i*) . /etc/bashrc ;; esac' > etc/profile
      '';
      config = {
        Entrypoint = [ "${instance.package}/bin/hermes" ];
        Env = [
          "LANG=C.UTF-8"
          "LC_ALL=C.UTF-8"
          "PATH=${containerPath instance}"
          "BASH_ENV=/etc/bashrc"
          "SHELL=/bin/bash"
          "SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
        ];
        User = "0:0";
        WorkingDir = "/var/lib/hermes/home";
      };
    };

  mkManagedConfig = name: instance:
    yamlFormat.generate "hermes-agent-${name}-managed.yaml" instance.settings;

  mountToVolume = target: mount:
    "${mount.source}:${target}:${if mount.readOnly then "ro" else "rw"}";

  automaticWriteSafeRoots = instance:
    [ "/var/lib/hermes" ]
    ++ mapAttrsToList (target: _: target) (filterAttrs (_: mount: !mount.readOnly) instance.mounts);

  resolvedWriteSafeRoots = instance:
    if instance.writeSafeRoots == null then automaticWriteSafeRoots instance else instance.writeSafeRoots;

  podmanInstanceCases = concatStringsSep "\n" (mapAttrsToList
    (name: instance: ''
      ${lib.escapeShellArg name})
        user=${lib.escapeShellArg instance.user}
        uid=${toString instance.uid}
        podman_home=${lib.escapeShellArg instance.podmanHome}
        container=${lib.escapeShellArg "hermes-agent-${name}"}
        ;;
    '')
    enabledInstances);

  hermesPodman = pkgs.pog {
    name = "hermes_podman";
    description = "run Podman commands for an isolated Hermes Agent";
    arguments = [
      {
        name = "agent";
        description = "Hermes Agent instance name";
      }
      {
        name = "podman_args";
        description = "Podman arguments, or shell for an interactive Bash session";
        variadic = true;
      }
    ];
    parsing = "non-interspersed";
    strict = true;
    script = helpers: ''
      [ "$#" -gt 0 ] || die "usage: hermes_podman AGENT {shell|PODMAN_ARGS...}"

      agent="$1"
      shift

      case "$agent" in
      ${podmanInstanceCases}
        *) die "Hermes Agent does not exist or is disabled: $agent" ;;
      esac

      [ "$#" -gt 0 ] || die "usage: hermes_podman AGENT {shell|PODMAN_ARGS...}"

      if [ "$1" = "shell" ]; then
        [ "$#" -eq 1 ] || die "usage: hermes_podman AGENT shell"
        set -- exec -it "$container" bash -li
      fi

      exec ${config.security.wrapperDir}/sudo -u "$user" \
        ${pkgs.coreutils}/bin/env \
          HOME="$podman_home" \
          XDG_RUNTIME_DIR="/run/user/$uid" \
          ${pkgs.bash}/bin/bash -c \
            'cd "$HOME" && exec /run/current-system/sw/bin/podman "$@"' \
            bash "$@"
    '';
  };

  mkContainer = name: instance:
    let
      containerName = "hermes-agent-${name}";
      image = mkImage name instance;
      paths = instancePaths instance;
      writeSafeRoots = resolvedWriteSafeRoots instance;
    in
    nameValuePair containerName {
      inherit (instance) autoStart environmentFiles ports;
      image = "localhost/hermes-agent-${name}:nixos";
      imageStream = image;
      pull = "never";
      cmd = instance.command;
      user = "0:0";
      workdir = "/var/lib/hermes/home";
      hostname = containerName;
      podman.user = instance.user;
      environment = optionalAttrs instance.enableNix
        {
          NIX_REMOTE = "daemon";
          NIX_PATH = "nixpkgs=${pkgs.path}";
          NIX_CONFIG = ''
            experimental-features = nix-command flakes
            flake-registry = ${flakeRegistry}
          '';
          NIX_SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
        } // instance.environment // {
        HERMES_HOME = "/var/lib/hermes";
        HERMES_MANAGED_DIR = "/etc/hermes";
        HOME = "/var/lib/hermes/home";
        PYTHONDONTWRITEBYTECODE = "1";
      } // optionalAttrs (writeSafeRoots != [ ]) {
        HERMES_WRITE_SAFE_ROOT = concatStringsSep ":" writeSafeRoots;
      };
      volumes = [
        "${paths.hermes}:/var/lib/hermes:rw"
      ]
      ++ optional (instance.settings != { }) "${mkManagedConfig name instance}:/etc/hermes/config.yaml:ro"
      ++ optionals instance.enableNix [
        "/nix/store:/nix/store:ro"
        "/nix/var/nix/daemon-socket:/nix/var/nix/daemon-socket:ro"
      ]
      ++ mapAttrsToList mountToVolume instance.mounts;
      capabilities.ALL = false;
      networks = optional (instance.network != null) instance.network;
      extraOptions = [
        "--security-opt=no-new-privileges"
        "--pids-limit=${toString instance.pidsLimit}"
        "--tmpfs=/run:rw,nosuid,nodev,size=64m"
        "--tmpfs=/tmp:rw,nosuid,nodev,size=512m"
        "--tmpfs=/var/tmp:rw,nosuid,nodev,size=256m"
      ]
      ++ optional instance.readOnlyRootFilesystem "--read-only"
      ++ optional (instance.cpus != null) "--cpus=${instance.cpus}"
      ++ optional (instance.memory != null) "--memory=${instance.memory}"
      ++ cfg.extraOptions
      ++ instance.extraOptions;
    };

  reservedMountTargets = instance: [
    "/etc/hermes/config.yaml"
    "/var/lib/hermes"
    "/var/lib/hermes/home"
  ] ++ optionals instance.enableNix [
    "/nix/store"
    "/nix/var/nix/daemon-socket"
  ];

  instanceAssertions = name: instance:
    let
      mountTargets = builtins.attrNames instance.mounts;
    in
    [
      {
        assertion = builtins.match "[a-z0-9][a-z0-9-]*" name != null;
        message = ''
          services.hermes-agent.instances.${name}: instance names may contain
          only lowercase letters, digits, and hyphens.
        '';
      }
      {
        assertion = lib.hasPrefix "/" instance.stateDir;
        message = "services.hermes-agent.instances.${name}.stateDir must be absolute.";
      }
      {
        assertion = lib.hasPrefix "/" instance.podmanHome;
        message = "services.hermes-agent.instances.${name}.podmanHome must be absolute.";
      }
      {
        assertion = instance.pidsLimit > 0;
        message = "services.hermes-agent.instances.${name}.pidsLimit must be positive.";
      }
      {
        assertion = instance.uid > 0;
        message = "services.hermes-agent.instances.${name}.uid must be positive.";
      }
      {
        assertion = builtins.all (target: lib.hasPrefix "/" target) mountTargets;
        message = "services.hermes-agent.instances.${name}.mounts targets must be absolute.";
      }
      {
        assertion = builtins.all (mount: lib.hasPrefix "/" mount.source) (builtins.attrValues instance.mounts);
        message = "services.hermes-agent.instances.${name}.mounts sources must be absolute.";
      }
      {
        assertion = builtins.all (target: !(builtins.elem target (reservedMountTargets instance))) mountTargets;
        message = "services.hermes-agent.instances.${name}.mounts overrides a module-managed path.";
      }
    ];
in
{
  options.services.hermes-agent = {
    enable = mkEnableOption "sandboxed Hermes Agent instances";

    package = mkOption {
      type = package;
      default = pkgs.hermes-agent;
      defaultText = literalExpression "pkgs.hermes-agent";
      description = "Default Hermes Agent package for all instances.";
    };

    extraOptions = mkOption {
      type = listOf str;
      default = [ ];
      description = ''
        Additional podman run options applied to every instance before its own
        extraOptions. Options such as --privileged, additional capabilities, or
        host namespace sharing weaken the sandbox.
      '';
    };

    instances = mkOption {
      type = attrsOf instanceType;
      default = { };
      description = "Hermes Agent instances, each isolated in its own rootless Podman container.";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = config.virtualisation.oci-containers.backend == "podman";
        message = "services.hermes-agent requires virtualisation.oci-containers.backend = \"podman\".";
      }
      {
        assertion =
          let
            users = mapAttrsToList (_: instance: instance.user) enabledInstances;
          in
          builtins.length users == builtins.length (unique users);
        message = "Each enabled services.hermes-agent instance must use a distinct host user.";
      }
      {
        assertion =
          let
            uids = mapAttrsToList (_: instance: instance.uid) enabledInstances;
          in
          builtins.length uids == builtins.length (unique uids);
        message = "Each enabled services.hermes-agent instance must use a distinct host UID.";
      }
    ] ++ flatten (mapAttrsToList instanceAssertions enabledInstances);

    users.groups = mapAttrs' (_: instance: nameValuePair instance.group { }) enabledInstances;

    users.users = mapAttrs'
      (
        _: instance:
          nameValuePair instance.user {
            inherit (instance) group uid;
            extraGroups = instance.supplementaryGroups;
            isSystemUser = true;
            home = instance.podmanHome;
            createHome = true;
            homeMode = "0700";
            linger = true;
            autoSubUidGidRange = true;
          }
      )
      enabledInstances;

    # crun exec reapplies the container's rlimits. Let the sudo session reach the
    # container's hard nofile limit even when PAM has a lower wildcard default.
    security.pam.loginLimits = lib.mkBefore (mapAttrsToList
      (_: instance: {
        domain = instance.user;
        type = "hard";
        item = "nofile";
        value = "unlimited";
      })
      enabledInstances);

    systemd.tmpfiles.rules = flatten (
      mapAttrsToList
        (
          _: instance:
            let
              paths = instancePaths instance;
            in
            [
              "d ${instance.stateDir} 0700 ${instance.user} ${instance.group} -"
              "d ${paths.hermes} 0700 ${instance.user} ${instance.group} -"
              "d ${paths.home} 0700 ${instance.user} ${instance.group} -"
              "d ${paths.home}/.ssh 0700 ${instance.user} ${instance.group} -"
              "d ${instance.podmanHome} 0700 ${instance.user} ${instance.group} -"
            ]
        )
        enabledInstances
    );

    environment.systemPackages = [ hermesPodman ];

    systemd.services = mapAttrs'
      (
        name: instance:
          nameValuePair "podman-hermes-agent-${name}" (
            {
              # Remove the previous dangling image after `imageStream` reloads; system autoPrune only covers root's store.
              serviceConfig.ExecStartPost = [ "-${lib.getExe config.virtualisation.podman.package} image prune -f" ];
            }
            // optionalAttrs instance.enableNix {
              wants = [ "nix-daemon.socket" ];
              after = [ "nix-daemon.socket" ];
              unitConfig.RequiresMountsFor = [ "/nix/store" ];
            }
          )
      )
      enabledInstances;

    virtualisation.oci-containers = {
      backend = "podman";
      containers = mapAttrs' mkContainer enabledInstances;
    };
  };
}
