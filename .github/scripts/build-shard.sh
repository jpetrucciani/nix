#!/usr/bin/env bash
set -euo pipefail

cmd="${1:-}"
shift || true

case "$cmd" in
preflight)
  attribute="lib.customPackageDrvPaths.$SYSTEM"
  if [[ $SYSTEM == "x86_64-linux" ]] && evaluator=$(bash .github/scripts/tool-cache.sh restore iets); then
    echo "Using cached iets for the package preflight"
    if IETS_NIX_FALLBACK=never "$evaluator" eval --json --timings --no-cache "git+file://$PWD#$attribute" >/dev/null; then
      exit 0
    fi
    echo "iets failed, retrying the package preflight with Nix"
  fi
  nix eval --json --no-write-lock-file ".#$attribute" >/dev/null
  ;;

select)
  shard_json=$(nix eval --json --no-write-lock-file --apply "targets:
      let
        names = builtins.attrNames targets;
        indexed = builtins.genList (i: { inherit i; name = builtins.elemAt names i; }) (builtins.length names);
        mine = builtins.filter (x: (x.i - (x.i / $TOTAL) * $TOTAL) == $SHARD) indexed;
      in
      map (x: {
        inherit (x) name;
        path = targets.\${x.name}.outPath;
      }) mine" ".#legacyPackages.$SYSTEM.__j_custom_targets")

  jq -r --arg sys "$SYSTEM" '.[] | ".#legacyPackages.\($sys).__j_custom_targets.\(.name | tojson)"' <<<"$shard_json" >"$RUNNER_TEMP/installables.txt"
  jq -r '.[].path' <<<"$shard_json" >"$RUNNER_TEMP/out-paths.txt"

  count=$(wc -l <"$RUNNER_TEMP/installables.txt" | tr -d ' ')
  echo "Shard $((SHARD + 1))/$TOTAL selected $count targets:"
  jq -r '.[].name' <<<"$shard_json"
  ;;

build)
  installables=()
  while IFS= read -r line; do
    [[ -n $line ]] && installables+=("$line")
  done <"$RUNNER_TEMP/installables.txt"

  if ((${#installables[@]} == 0)); then
    echo "No targets assigned to this shard."
    exit 0
  fi

  nix --show-trace build --no-link --keep-going -L "${installables[@]}"
  ;;

cache)
  if [[ ! -f "$RUNNER_TEMP/out-paths.txt" ]]; then
    echo "No shard output list generated; skipping cache upload."
    exit 0
  fi

  realized=()
  while IFS= read -r path; do
    if [[ -n $path && -e $path ]]; then
      realized+=("$path")
    fi
  done <"$RUNNER_TEMP/out-paths.txt"

  echo "Caching ${#realized[@]} realized output(s)"
  if ((${#realized[@]} == 0)); then
    exit 0
  fi

  if [[ $SYSTEM == "x86_64-linux" ]]; then
    bash .github/scripts/tool-cache.sh run ci_cache "${realized[@]}"
  else
    nix run --no-write-lock-file ".#lib.ciTools.$SYSTEM.ci_cache" -- "${realized[@]}"
  fi
  ;;

*)
  echo "usage: $0 {preflight|select|build|cache}" >&2
  exit 2
  ;;
esac
