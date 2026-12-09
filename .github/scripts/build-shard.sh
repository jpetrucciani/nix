#!/usr/bin/env bash
set -euo pipefail

cmd="${1:-}"
shift || true

restore_jix() {
  bash .github/scripts/tool-cache.sh restore jix
}

case "$cmd" in
preflight)
  attribute="lib.customPackageDrvPaths.$SYSTEM"
  if evaluator=$(restore_jix); then
    echo "Using cached jix for the package preflight"
    if "$evaluator" eval --json --no-write-lock-file --cache --stats ".#$attribute" >/dev/null; then
      exit 0
    fi
    echo "jix failed, retrying the package preflight with Nix"
  fi
  nix eval --json --no-write-lock-file ".#$attribute" >/dev/null
  ;;

select)
  select_apply="targets:
      let
        names = builtins.attrNames targets;
        indexed = builtins.genList (i: { inherit i; name = builtins.elemAt names i; }) (builtins.length names);
        mine = builtins.filter (x: (x.i - (x.i / $TOTAL) * $TOTAL) == $SHARD) indexed;
      in
      map (x: {
        inherit (x) name;
        path = targets.\${x.name}.outPath;
      }) mine"
  select_attr=".#legacyPackages.$SYSTEM.__j_custom_targets"
  shard_json=""
  if evaluator=$(restore_jix); then
    echo "Using cached jix for shard selection"
    if ! shard_json=$("$evaluator" eval --json --no-write-lock-file --cache --apply "$select_apply" "$select_attr"); then
      echo "jix shard selection failed, retrying with Nix"
      shard_json=""
    fi
  fi
  if [[ -z $shard_json ]]; then
    shard_json=$(nix eval --json --no-write-lock-file --apply "$select_apply" "$select_attr")
  fi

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

  if evaluator=$(restore_jix); then
    echo "Using cached jix to build ${#installables[@]} shard target(s)"
    "$evaluator" --show-trace build --no-link --keep-going -L --no-write-lock-file --cache "${installables[@]}"
  else
    nix --show-trace build --no-link --keep-going -L --no-write-lock-file "${installables[@]}"
  fi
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
  elif evaluator=$(restore_jix); then
    "$evaluator" run --no-write-lock-file --cache ".#lib.ciTools.$SYSTEM.ci_cache" -- "${realized[@]}"
  else
    nix run --no-write-lock-file ".#lib.ciTools.$SYSTEM.ci_cache" -- "${realized[@]}"
  fi
  ;;

*)
  echo "usage: $0 {preflight|select|build|cache}" >&2
  exit 2
  ;;
esac
