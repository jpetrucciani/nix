# This overlay provides the `hax` library, which contains useful functions and other packages and configurations.
final: prev:
(x: { hax = x; }) (
  with prev;
  with lib;
  lib // rec {
    inherit (stdenv.hostPlatform) isLinux isDarwin isAarch64;
    inherit (pkgs) fetchFromGitHub;

    isM1 = isDarwin && isAarch64;
    isX86Mac = isDarwin && !isAarch64;
    isArmLinux = isAarch64 && isLinux;
    isNixDarwin = builtins.getEnv "NIXDARWIN_CONFIG" != "";
    isWSL = builtins.pathExists "/proc/sys/fs/binfmt_misc/WSLInterop";
    isNixOS = builtins.pathExists "/etc/NIXOS";
    isNixOSWSL = isWSL && isNixOS;

    cudaDriverPath = { isWSL }: if isWSL then "/usr/lib/wsl/lib" else "/run/opengl-driver/lib";
    nvidiaLdPath = if isWSL || isNixOS then cudaDriverPath { inherit isWSL; } else "";

    wslCudaWrapperArgs = { includeDriverTools ? false }:
      let driverPath = cudaDriverPath { isWSL = true; };
      in [ "--prefix" "LD_LIBRARY_PATH" ":" driverPath ]
      ++ optionals includeDriverTools [ "--prefix" "PATH" ":" driverPath ];

    wrapWslCuda = { package, programs }:
      final.symlinkJoin {
        name = "${package.name}-wsl";
        paths = [ package ];
        nativeBuildInputs = [ final.makeWrapper ];
        postBuild = ''
          for program in ${escapeShellArgs programs}; do
            wrapProgram "$out/bin/$program" ${escapeShellArgs (wslCudaWrapperArgs { })}
          done
        '';
        inherit (package) meta;
        passthru = removeAttrs (package.passthru or { }) [ "wsl" ];
      };

    attrIf = check: name: if check then name else null;
    attrHash = attrs: builtins.hashString "sha256" (builtins.toJSON attrs);
    # attrIf helpers
    ifIsLinux = attrIf isLinux;
    ifIsArmLinux = attrIf isArmLinux;
    ifIsNixDarwin = attrIf isNixDarwin;
    ifIsDarwin = attrIf isDarwin;
    ifIsM1 = attrIf isM1;

    pythonPackageOverlay =
      overlay: attr: self: super:
      let
        pyOverlay = a: {
          ${a} = self.lib.fix (py:
            super.${a}.override (old: {
              self = py;
              packageOverrides = self.lib.composeExtensions
                (old.packageOverrides or (_: _: { }))
                overlay;
            }));
        };
      in
      if builtins.isList attr then
        (builtins.zipAttrsWith (_: builtins.head) (map pyOverlay attr)) else pyOverlay attr;

    ssh = rec {
      github = ''
        Host github.com
          User git
          Hostname github.com
          PreferredAuthentications publickey
      '';
      mac_meme = ''
        XAuthLocation /opt/X11/bin/xauth
      '';
      config = ''
        Include config.d/*

        Host *
          User jacobi
          PasswordAuthentication no
          Compression yes
          IdentitiesOnly yes
          # secure stuff
          Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com,aes256-ctr
          KexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com,curve25519-sha256,curve25519-sha256@libssh.org,diffie-hellman-group16-sha512,diffie-hellman-group18-sha512,diffie-hellman-group-exchange-sha256
          MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,umac-128-etm@openssh.com
          HostKeyAlgorithms ${if isDarwin then "-ecdsa-*,sk-ecdsa-*,webauthn-*,ssh-rsa*" else "ssh-mldsa44-ed25519,ssh-mldsa44-ed25519-cert,ssh-ed25519,ssh-ed25519-cert-v01@openssh.com,sk-ssh-ed25519@openssh.com,sk-ssh-ed25519-cert-v01@openssh.com,rsa-sha2-512,rsa-sha2-256"}
          PubkeyAcceptedAlgorithms ${if isDarwin then "-ecdsa-*,sk-ecdsa-*,webauthn-*,ssh-rsa*" else "ssh-mldsa44-ed25519,ssh-mldsa44-ed25519-cert,ssh-ed25519,ssh-ed25519-cert-v01@openssh.com,sk-ssh-ed25519@openssh.com,sk-ssh-ed25519-cert-v01@openssh.com,rsa-sha2-512,rsa-sha2-256"}
          ${optionalString isDarwin mac_meme}
      '';
    };

    mapAttrValues = f: mapAttrs (_: f);
    fakePlatform = x:
      x.overrideAttrs (
        attrs: {
          meta = attrs.meta or { } // { platforms = lib.platforms.all; };
        }
      );
    prefixIf = b: x: y: if b then x + y else y;
    optList = conditional: list: if conditional then list else [ ];
    mapLines = f: s:
      concatMapStringsSep "\n" (l: if l != "" then f l else l)
        (splitString "\n" s);
    words = splitString " ";
    alias = name: x:
      writeShellScriptBin name
        ''exec ${if isDerivation x then getExe x else x} "$@"'';
    overridePackage = pkg:
      let
        path = head (splitString ":" pkg.meta.position);
      in
      final.callPackage path;
    nix-direnv = prev.nix-direnv.override { inherit (prev) nix; };
    excludeLines = f: text:
      concatStringsSep "\n" (filter (x: !f x) (splitString "\n" text));
    drvs = x:
      if isDerivation x || isList x then
        flatten x
      else
        flatten (mapAttrsToList (_: drvs) x);
    writeBashBinChecked = name: text:
      stdenv.mkDerivation {
        inherit name text;
        dontUnpack = true;
        passAsFile = "text";
        nativeBuildInputs = [ shellcheck ];
        installPhase = ''
          mkdir -p $out/bin
          echo '#!${final.bash}/bin/bash' > $out/bin/${name}
          cat $textPath >> $out/bin/${name}
          chmod +x $out/bin/${name}
          shellcheck $out/bin/${name}
        '';
        meta.mainProgram = name;
      };
    pythonScriptRuffConfig = ./hax/python-script/ruff.toml;
    pythonScriptTyConfig = ./hax/python-script/ty.toml;
    writePythonApplication =
      { name
      , src ? null
      , text ? null
      , python ? final.python313
      , pythonVersion ? python.pythonVersion
      , libraries ? [ ]
      , runtimeInputs ? [ ]
      , runtimeEnv ? null
      , inheritPath ? false
      , ruffConfig ? pythonScriptRuffConfig
      , tyConfig ? pythonScriptTyConfig
      , meta ? { }
      , passthru ? { }
      }:
      let
        pythonVersionMatch = builtins.match "([0-9]+)\\.([0-9]+)" pythonVersion;
        ruffPythonVersion = "py${concatStrings pythonVersionMatch}";
        selectedLibraries =
          if builtins.isFunction libraries then libraries python.pkgs else libraries;
        pythonEnv =
          if builtins.length selectedLibraries == 0
          then python
          else python.withPackages (_: selectedLibraries);
        script = if src != null then src else writeText "${name}.py" text;
        scriptArg = escapeShellArg "${script}";
        pythonInterpreterArg = escapeShellArg pythonEnv.interpreter;
        pythonVersionArg = escapeShellArg pythonVersion;
        ruffConfigArg = escapeShellArg "${ruffConfig}";
        ruffPythonVersionArg = escapeShellArg ruffPythonVersion;
        tyConfigArg = escapeShellArg "${tyConfig}";
        checkedScript = runCommandLocal "${name}-checked.py"
          {
            nativeBuildInputs = [ ruff ty ];
          }
          ''
            export RUFF_CACHE_DIR="$TMPDIR/ruff-cache"

            ${getExe ruff} check \
              --config ${ruffConfigArg} \
              --target-version ${ruffPythonVersionArg} \
              ${scriptArg}
            ${getExe ruff} format \
              --check \
              --config ${ruffConfigArg} \
              --target-version ${ruffPythonVersionArg} \
              ${scriptArg}
            ${getExe' ty "ty"} check \
              --color never \
              --config-file ${tyConfigArg} \
              --no-progress \
              --python ${pythonInterpreterArg} \
              --python-version ${pythonVersionArg} \
              ${scriptArg}

            cp ${scriptArg} "$out"
          '';
      in
      assert assertMsg ((src == null) != (text == null))
        "writePythonApplication requires exactly one of src or text";
      assert assertMsg (pythonVersionMatch != null)
        "writePythonApplication pythonVersion must be in major.minor form";
      final.writeShellApplication {
        inherit
          inheritPath
          name
          runtimeEnv
          runtimeInputs
          ;
        meta = { mainProgram = name; } // meta;
        passthru = { inherit checkedScript; } // passthru;
        text = ''
          exec ${pythonInterpreterArg} ${escapeShellArg (toString checkedScript)} "$@"
        '';
      };
    getJson = url: sha256:
      let
        text = fetchurl {
          inherit url sha256;
        };
      in
      fromJSON (readFile text);
    drvsExcept = x: e:
      with { excludeNames = concatMap attrNames (attrValues e); };
      flatten (drvs (filterAttrsRecursive (n: _: !elem n excludeNames) x));
    qlScript = name: command:
      (writeBashBinChecked name ''
        ${pkgs.up}/bin/up --unsafe-full-throttle -c '${command}'
      '');

    git-trim = writeBashBinChecked "git-trim" (readFile ../scripts/git-trim.sh);

    docker_aliases = rec {
      # docker
      d = "docker";
      da = "${d} ps -a";
      daq = "${d} ps -aq";
      di = "${d} images";
      drma = "${d} stop $(${daq}) && ${d} rm -f $(${daq})";
    };

    kubernetes_aliases = {
      # k8s
      k = "kubectl";
      kx = "kubectx";
      ka = "kubectl get pods";
    };

    basePythonPackages = p: with p; [
      # common use case
      gamble
      httpx
      cryptography

      # text
      anybadge
      tabulate
      beautifulsoup4

      # data
      numpy
      pandas
      polars

      # my types (for nixpkgs)
      boto3-stubs
      botocore-stubs
    ]
    ++ (optList (!isM1) [ ])
    ++ (optList isLinux [ ])
    ;

    filterSrc =
      { path
      , name ? "source"
      , default_ignores ? [
          ".db"
          ".git"
          ".mypy_cache"
          ".ruff_cache"
          ".terraform"
          "*.logs"
          "bin"
          "build"
          "dist"
          "logs"
          "node_modules"
          "tmp"
          "venv"
        ]
      , extra_ignore ? [ ]
      }:
      builtins.path {
        inherit name path;
        filter = final.nix-gitignore.gitignoreFilterPure
          (_: _: true)
          (final.nix-gitignore.withGitignoreFile (default_ignores ++ extra_ignore) path)
          path;
      };

    exportFilterPath = names:
      let
        grepV = lib.concatMapStrings (n: " | grep -v ${n}") names;
        tr = "${final.busybox}/bin/tr";
      in
      ''
        export PATH=$(echo $PATH | ${tr} ':' '\n' ${grepV} | ${tr} '\n' ':')
      '';
  }
)
