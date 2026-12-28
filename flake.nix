{
  inputs = {
    nixpkgs.url = "nixpkgs/nixos-unstable-small";
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-compat = {
      flake = false;
      url = "github:edolstra/flake-compat";
    };
    hex = {
      url = "github:jpetrucciani/hex";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pog.follows = "pog";
      inputs.flake-compat.follows = "flake-compat";
    };
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    nix-darwin = {
      flake = true;
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Keep nix2container's own nixpkgs pin; newer skopeo breaks its vendor/containers/image patch.
    nix2container.url = "github:nlewo/nix2container?ref=d6d89f6dd7ed98b56f7dd783047983ef941bf4f9";
    nixos-hardware = {
      flake = true;
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-modded-minecraft-servers = {
      url = "github:mkaito/nixos-modded-minecraft-servers/68f2066499c035fd81c9dacfea2f512d6b0b62e5";
      flake = false;
    };
    nix-std.url = "github:chessai/nix-std";
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
    };
    pog = {
      url = "github:jpetrucciani/pog";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
    };
    treefmt-nix = {
      url = "github:jpetrucciani/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    vscode-server = {
      url = "github:nix-community/nixos-vscode-server";
      flake = false;
    };
    # uv
    uv2nix = {
      url = "github:adisbladis/uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
    };
    pyproject-nix = {
      url = "github:pyproject-nix/pyproject.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    pyproject-build-systems = {
      url = "github:pyproject-nix/build-system-pkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
      inputs.uv2nix.follows = "uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  nixConfig = {
    extra-substituters = [ "https://cache.g7c.us" ];
    extra-trusted-public-keys = [ "cache.g7c.us:dSWpE2B5zK/Fahd7npIQWM4izRnVL+a4LiCAnrjdoFY=" ];
  };

  outputs = { self, ... }:
    let
      inherit (self.inputs.nixpkgs) lib;
      inherit (constants) machines;
      constants = import ./hosts/constants.nix;
      forAllSystems = lib.genAttrs [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      packageSets = forAllSystems
        (system: import ./. { flake = self; inherit system; });
      formatter = forAllSystems (system: (import ./mods/jfmt.nix {
        pkgs = self.inputs.nixpkgs.legacyPackages.${system};
        treefmtLib = self.inputs.treefmt-nix.lib;
      }).jfmt);
      ciTools = forAllSystems (system: import ./mods/ci-tools.nix {
        inherit (self) inputs;
        inherit system;
      });
      nix2containerPkgs = packageSets.x86_64-linux.nix2container;
      upstreamPackageSets = forAllSystems
        (system: import self.inputs.nixpkgs {
          inherit system;
          config = packageSets.${system}.config;
        });
      overlayDelta = forAllSystems
        (system: import ./overlay-delta.nix {
          local = packageSets.${system};
          overlays = import ./overlays.nix;
          root = ./.;
          upstream = upstreamPackageSets.${system};
        });
      customPackageDrvPaths = forAllSystems
        (system: lib.mapAttrs (_: package: package.drvPath) packageSets.${system}.__j_eval_packages);
      autoUpdatePackages = forAllSystems
        (system: builtins.attrNames (lib.filterAttrs
          (_: package:
            package ? passthru
            && package.passthru ? updateScript
            && !(package.passthru.skipUpdate or false))
          packageSets.${system}.__j_packages));
      packages = forAllSystems
        (system: packageSets.${system}.__j_packages);
      foundryConfiguration = self.inputs.nixpkgs.lib.nixosSystem {
        pkgs = packageSets.x86_64-linux;
        specialArgs = { flake = self; machine-name = "foundry"; };
        modules = [
          ./hosts/global.nix
          ./hosts/foundry/configuration.nix
          ./hosts/foundry/images.nix
        ];
      };
      foundryImageVariants = foundryConfiguration.config.system.build.images;
    in
    {
      inherit formatter packages;
      nixosModules = {
        agy-remote = import ./hosts/modules/servers/agy-remote.nix;
        codex-remote = import ./hosts/modules/servers/codex-remote.nix;
        claude-code-remote = import ./hosts/modules/servers/claude-code-remote.nix;
        clockbound = import ./hosts/modules/servers/clockbound.nix;
        dagu = import ./hosts/modules/servers/dagu.nix;
      };
      apps = forAllSystems (system: {
        jfmt = {
          type = "app";
          program = "${formatter.${system}}/bin/jfmt";
          meta.description = "Run the repository formatter and linters.";
        };
        check-doc-links = {
          type = "app";
          program = "${ciTools.${system}.check_doc_links}/bin/check-doc-links";
          meta.description = "Validate local markdown links across the repository.";
        };
        check-readme-index = {
          type = "app";
          program = "${ciTools.${system}.check_readme_index}/bin/check-readme-index";
          meta.description = "Validate README.md directory indexes against the filesystem.";
        };
        check-vale = {
          type = "app";
          program = "${ciTools.${system}.check_vale}/bin/check-vale";
          meta.description = "Run Vale prose linting over tracked Markdown files.";
        };
        ndiff = {
          type = "app";
          program = "${packageSets.${system}.ndiff}/bin/ndiff";
          meta.description = "Compare one local overlay derivation with pinned upstream nixpkgs.";
        };
        overlay-check = {
          type = "app";
          program = "${packageSets.${system}.overlay-check}/bin/overlay-check";
          meta.description = "Build selected overlay attributes, or every buildable package under pkgs/.";
        };
        overlay-diff = {
          type = "app";
          program = "${packageSets.${system}.overlay-diff}/bin/overlay-diff";
          meta.description = "Show top-level attributes declared by local overlays compared with pinned nixpkgs.";
        };
      });
      legacyPackages = packageSets;
      lib = lib // {
        inherit autoUpdatePackages ciTools customPackageDrvPaths overlayDelta;
      };
      inherit (nix2containerPkgs) nix2container;
      pins = self.inputs;
      devShells = forAllSystems (
        system:
        let
          pkgs = packageSets.${system};
        in
        {
          default = pkgs.mkShell {
            name = "nix";
            buildInputs = [
              pkgs.bun
              formatter.${system}
              pkgs.nixup
            ];
          };
        }
      );

      checks = forAllSystems (
        system:
        let
          pkgs = packageSets.${system};
          pogScriptGroups = lib.filterAttrs
            (name: value: lib.hasSuffix "_pog_scripts" name && builtins.isList value)
            pkgs;
          pogScripts = lib.concatLists (builtins.attrValues pogScriptGroups)
            ++ [ pkgs.hms ]
            ++ builtins.attrValues pkgs.hmx;
          # Bash syntax checks and ShellCheck only read the source, so avoid building script dependencies.
          pogScriptSources = map
            (script:
              pkgs.writeText
                "${script.meta.mainProgram or script.name}.bash"
                (builtins.unsafeDiscardStringContext script.text))
            pogScripts
          ++ [
            (pkgs.writeText
              "hms-darwin.bash"
              (builtins.unsafeDiscardStringContext packageSets.aarch64-darwin.hms.text))
          ];
          checkPogScripts = pkgs.runCommand "check-pog-scripts"
            {
              nativeBuildInputs = [ pkgs.shellcheck ];
            }
            ''
              checked=0
              for script in ${lib.escapeShellArgs pogScriptSources}; do
                echo "checking $script"
                ${pkgs.bash}/bin/bash -n "$script"
                shellcheck --shell=bash "$script"
                checked=$((checked + 1))
              done

              if [ "$checked" -eq 0 ]; then
                echo "no exported pog scripts were discovered" >&2
                exit 1
              fi

              printf 'validated %s pog scripts\n' "$checked" > "$out"
            '';
          nixupTemplateDrvPaths = map (pkg: pkg.drvPath) ([
            pkgs.bintools
            pkgs.bun
            pkgs.cargo-zigbuild
            pkgs.clang
            pkgs.crystal
            pkgs.dotnet-runtime_9
            pkgs.dotnet-sdk_9
            pkgs.dotnetPackages.Nuget
            pkgs.go
            pkgs.go-tools
            pkgs.gopls
            pkgs.gradle
            pkgs.jfmt
            pkgs.netcoredbg
            pkgs.nim
            pkgs.nimble
            pkgs.nixup
            pkgs.nodejs_22
            pkgs.openssl
            pkgs.pkg-config
            pkgs.postgresql_16
            pkgs.python314
            pkgs.ruff
            pkgs.shards
            pkgs.tektite
            pkgs.terraform
            pkgs.terraform-ls
            pkgs.terrascan
            pkgs.uv
            pkgs.vlang
            pkgs.zlib
            pkgs.zulu
            pkgs.beamPackages.elixir
            pkgs.beamPackages.hex
            pkgs.ocamlPackages.dune_3
            pkgs.ocamlPackages.findlib
            pkgs.ocamlPackages.ocaml
            pkgs.ocamlPackages.ocaml-lsp
            pkgs.ocamlPackages.ocamlformat
          ] ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
            pkgs.inotify-tools
            pkgs.cudaPackages.cudatoolkit
          ] ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
            pkgs.terminal-notifier
          ]);
          checkNixup =
            let
              attrCount = builtins.deepSeq nixupTemplateDrvPaths (builtins.length nixupTemplateDrvPaths);
            in
            pkgs.runCommand "check-nixup"
              {
                nativeBuildInputs = [ pkgs._nix pkgs.nixup ];
              }
              ''
                set -euo pipefail
                export HOME="$TMPDIR/home"
                export NIX_STATE_DIR="$TMPDIR/nix-state"
                src_dir="$TMPDIR/src"
                mkdir -p "$HOME" "$NIX_STATE_DIR" "$src_dir"

                run_case() {
                  local case_name="$1"
                  shift
                  local work_dir="$TMPDIR/case-$case_name"
                  mkdir -p "$work_dir"
                  (
                    cd "$work_dir"
                    nixup --srcpath "$src_dir" "$@" > default.nix
                    nix-instantiate --parse default.nix >/dev/null
                    test -s .gitignore
                  )
                }

                run_case default
                run_case web-and-data --with_bun --with_node --with_golang --with_python --with_uv --with_terraform --with_db_pg --with_db_redis
                test -s "$TMPDIR/case-web-and-data/pyproject.toml"
                run_case systems --with_crystal --with_dotnet --with_elixir --with_java --with_nim --with_ocaml --with_tektite --with_vlang --with_nvidia

                for removed_flag in --with_ruby --with_php; do
                  if nixup --srcpath "$src_dir" "$removed_flag" >/dev/null 2>&1; then
                    echo "expected removed flag $removed_flag to fail" >&2
                    exit 1
                  fi
                done

                printf 'validated nixup templates and %s template package attributes\n' ${toString attrCount} > "$out"
              '';
          localNixosModulePaths = lib.filter
            (path:
              let
                pathString = toString path;
              in
              lib.hasSuffix ".nix" pathString
              && !lib.hasInfix "/darwin/" pathString)
            (lib.filesystem.listFilesRecursive ./hosts/modules);
          nixosModuleCatalogue = self.inputs.nixpkgs.lib.nixosSystem {
            pkgs = packageSets.x86_64-linux;
            specialArgs = { flake = self; machine-name = "module-catalogue"; };
            modules = localNixosModulePaths ++ [
              self.inputs.agenix.nixosModules.default
              { system.stateVersion = "26.05"; }
            ];
          };
          darwinModuleCatalogue = self.inputs.nix-darwin.lib.darwinSystem {
            pkgs = packageSets.aarch64-darwin;
            specialArgs = { flake = self; machine-name = "module-catalogue"; };
            modules = [
              ./hosts/global_darwin.nix
              ./hosts/common_darwin.nix
              { system.stateVersion = 5; }
            ] ++ import ./hosts/modules/darwin;
          };
          isLocalModuleOption = option: builtins.any
            (declaration: lib.hasInfix "/hosts/modules/" (toString declaration))
            option.declarations;
          localNixosModuleDocs = builtins.filter isLocalModuleOption
            (lib.optionAttrSetToDocList nixosModuleCatalogue.options);
          localDarwinModuleDocs = builtins.filter isLocalModuleOption
            (lib.optionAttrSetToDocList darwinModuleCatalogue.options);
          checkModuleOptions = platform: docs:
            let
              optionCount = builtins.deepSeq docs (builtins.length docs);
            in
            pkgs.runCommand "check-${platform}-module-options" { } ''
              if [ ${toString optionCount} -eq 0 ]; then
                echo "no local ${platform} module options were discovered" >&2
                exit 1
              fi

              printf 'validated %s local ${platform} module options\n' ${toString optionCount} > "$out"
            '';
          agentRemoteTests = import ./tests/agent-remote.nix {
            inherit (self.inputs) nixpkgs;
            inherit pkgs;
            modules = self.nixosModules;
          };
        in
        (lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          check-nixup = checkNixup;
          check-pog-scripts = checkPogScripts;
          snowball-api-manifest = pkgs.snowball.api.tests.manifest;
          snowball-api-script = pkgs.snowball.api.tests.script;
          snowball-api-rpm = pkgs.snowball.api.tests.rpm;
          snowball-api-rpm-portable = pkgs.snowball.api.tests.rpmPortable;
          snowball-api-uv-manifest = pkgs.snowball.api-uv.tests.manifest;
          snowball-api-uv-script = pkgs.snowball.api-uv.tests.script;
          snowball-api-uv-rpm = pkgs.snowball.api-uv.tests.rpm;
          snowball-api-uv-rpm-portable = pkgs.snowball.api-uv.tests.rpmPortable;
          snowball-dagu-manifest = pkgs.snowball.dagu.tests.manifest;
          snowball-dagu-script = pkgs.snowball.dagu.tests.script;
          snowball-dagu-rpm = pkgs.snowball.dagu.tests.rpm;
          snowball-dagu-rpm-portable = pkgs.snowball.dagu.tests.rpmPortable;
          snowball-manifest = pkgs.snowball.earlyoom.tests.manifest;
          snowball-script = pkgs.snowball.earlyoom.tests.script;
          snowball-rpm = pkgs.snowball.earlyoom.tests.rpm;
          snowball-rpm-portable = pkgs.snowball.earlyoom.tests.rpmPortable;
          snowball-nvme-manifest = pkgs.snowball.nvme-exporter.tests.manifest;
          snowball-nvme-script = pkgs.snowball.nvme-exporter.tests.script;
          snowball-nvme-rpm = pkgs.snowball.nvme-exporter.tests.rpm;
          snowball-nvme-rpm-portable = pkgs.snowball.nvme-exporter.tests.rpmPortable;
          snowball-palantir-manifest = pkgs.snowball.palantir.tests.manifest;
          snowball-palantir-script = pkgs.snowball.palantir.tests.script;
          snowball-palantir-rpm = pkgs.snowball.palantir.tests.rpm;
          snowball-palantir-rpm-portable = pkgs.snowball.palantir.tests.rpmPortable;
        }) // (lib.optionalAttrs (system == "x86_64-linux") {
          agent-remote-eval = agentRemoteTests.eval;
          agent-remote-vm = agentRemoteTests.vm;
          module-options-darwin = checkModuleOptions "darwin" localDarwinModuleDocs;
          module-options-nixos = checkModuleOptions "nixos" localNixosModuleDocs;
        })
      );

      nixosConfigurations = builtins.listToAttrs
        (map
          (name:
            {
              inherit name;
              value = self.inputs.nixpkgs.lib.nixosSystem {
                pkgs = packageSets.x86_64-linux;
                specialArgs = { flake = self; machine-name = name; };
                modules = [
                  ./hosts/global.nix
                  ./hosts/base.nix
                  ./hosts/${name}/configuration.nix
                  self.inputs.agenix.nixosModules.default
                ];
              };
            })
          machines.nixos
        );

      darwinConfigurations = builtins.listToAttrs
        (map
          (name: {
            inherit name;
            value = self.inputs.nix-darwin.lib.darwinSystem {
              pkgs = packageSets.aarch64-darwin;
              specialArgs = { flake = self; machine-name = name; };
              modules = [
                ./hosts/global_darwin.nix
                ./hosts/common_darwin.nix
                ./hosts/base_darwin.nix
                ./hosts/${name}/configuration.nix
              ] ++ import ./hosts/modules/darwin;
            };
          })
          machines.darwin
        );

      osImages = lib.getAttrs [
        "amazon"
        "azure"
        "digital-ocean"
        "google-compute"
        "google-compute-cuda"
        "hyperv"
        "iso"
        "iso-installer"
        "proxmox"
        "virtualbox"
        "vmware"
      ]
        foundryImageVariants;

    };
}
