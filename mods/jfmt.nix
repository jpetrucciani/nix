{ pkgs
, treefmtLib ? pkgs.treefmt-nix
, writeShellScriptBin ? pkgs.writeShellScriptBin
}:
let
  inherit (pkgs.lib) recursiveUpdate;
  oxfmt = {
    printWidth = 120;
    arrowParens = "always";
    singleQuote = true;
    tabWidth = 2;
    useTabs = false;
    semi = true;
    bracketSpacing = true;
    bracketSameLine = false;
    proseWrap = "preserve";
    trailingComma = "all";
    ignorePatterns = [ "flake.lock" ];
  };

  jfmt =
    let
      defaults = {
        binName = "jfmt";
        defaultPrograms = {
          # python
          black.enable = true;
          # ruff-check.enable = true;

          # nix
          nixpkgs-fmt.enable = true;
          deadnix = {
            enable = true;
            no-lambda-arg = true;
            no-underscore = true;
          };
          statix.enable = true;

          # js/md/yaml/etc.
          oxfmt = {
            enable = true;
            settings = oxfmt;
          };

          # bash
          shellcheck.enable = true;
          shfmt.enable = true;
        };
        extraPrograms = { };
        defaultGlobalExcludes = [
          ".dockerignore"
          ".env"
          ".envrc"
          ".prettierignore"
          ".terraformignore"
          "*.age"
          "*.conf"
          "*.csv"
          "*.ico"
          "*.ini"
          "*.jpeg"
          "*.jpg"
          "*.kube"
          "*.pem"
          "*.plist"
          "*.png"
          "*.repo"
          "*.rst"
          "*.service"
          "*.svg"
          "*.timer"
          "*.toml"
          "*.txt"
          "*.vsix"
          "*.xml"
          "*/.dockerignore"
          "*/.env"
          "*/.envrc"
          "*/.gitignore"
          "*/.prettierignore"
          "*/.terraformignore"
          "*/LICENSE"
          "flake.lock"
          "ignore"
          "LICENSE"
        ];
        extraGlobalExcludes = [ ];
        extraFormatter = { };
      };
      fn =
        { binName
        , defaultPrograms
        , extraPrograms
        , defaultGlobalExcludes
        , extraGlobalExcludes
        , extraFormatter
        , extraTreefmt ? { }
        , projectRootFile ? null
        , projectRootFiles ? [
            ".git"
            ".jj"
            "flake.nix"
            ".envrc"
            "default.nix"
          ]
        }:
        let
          _t = treefmtLib.mkWrapper pkgs (recursiveUpdate
            {
              inherit projectRootFile;
              programs = recursiveUpdate defaultPrograms extraPrograms;
              settings.global.excludes = defaultGlobalExcludes ++ extraGlobalExcludes;
              settings.formatter = { shellcheck.options = [ "-x" ]; } // extraFormatter;
            }
            extraTreefmt);
          script =
            if projectRootFile != null then
              ''
                exec ${_t}/bin/treefmt "$@"
              ''
            else
              ''
                set -euo pipefail
                unset PRJ_ROOT

                has_root_override=0
                if [ -n "''${TREEFMT_TREE_ROOT:-}" ] || [ -n "''${TREEFMT_TREE_ROOT_FILE:-}" ] || [ -n "''${TREEFMT_TREE_ROOT_CMD:-}" ]; then
                  has_root_override=1
                fi

                work_dir=""
                args=("$@")
                i=0
                while [ "$i" -lt "''${#args[@]}" ]; do
                  arg="''${args[$i]}"
                  case "$arg" in
                    --)
                      break
                      ;;
                    -h|--help|--version|--init|--completion|--completion=*|--tree-root|--tree-root=*|--tree-root-file|--tree-root-file=*|--tree-root-cmd|--tree-root-cmd=*)
                      has_root_override=1
                      ;;
                    -C|--working-dir)
                      if [ $((i + 1)) -lt "''${#args[@]}" ]; then
                        work_dir="''${args[$((i + 1))]}"
                        i=$((i + 1))
                      fi
                      ;;
                    --working-dir=*)
                      work_dir="''${arg#--working-dir=}"
                      ;;
                    -C?*)
                      work_dir="''${arg#-C}"
                      ;;
                  esac
                  i=$((i + 1))
                done

                if [ "$has_root_override" -eq 1 ]; then
                  exec ${_t}/bin/treefmt "$@"
                fi

                start_dir="$PWD"
                if [ -n "$work_dir" ] && [ -d "$work_dir" ]; then
                  start_dir="$(cd -- "$work_dir" && pwd -P)"
                fi

                find_root() {
                  local dir marker
                  for marker in ${pkgs.lib.escapeShellArgs projectRootFiles}; do
                    dir="$start_dir"
                    while true; do
                      if [ -e "''${dir%/}/$marker" ]; then
                        printf '%s\n' "$dir"
                        return 0
                      fi
                      if [ "$dir" = "/" ] || [ "$dir" = "//" ]; then
                        break
                      fi
                      dir="''${dir%/*}"
                      [ -n "$dir" ] || dir="/"
                    done
                  done
                  printf '%s\n' "$start_dir"
                }

                tree_root="$(find_root)"
                exec ${_t}/bin/treefmt --tree-root "$tree_root" "$@"
              '';
        in
        writeShellScriptBin binName script;
      result = fn defaults;
      treefmt = result // {
        override = newArgs: fn (defaults // newArgs);
        overrideWithDefaults = newArgs: fn (recursiveUpdate defaults newArgs);
      };
    in
    treefmt // {
      __functor = _: treefmt.override;
    };
in
{ inherit jfmt oxfmt; }
