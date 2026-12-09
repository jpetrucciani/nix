#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.."

operation=${1:-}
tool=${2:-}
case "$operation" in
key | restore | run | publish) ;;
*)
  echo "Usage: bash $0 {key|restore|run|publish} TOOL [ARGS...]" >&2
  exit 2
  ;;
esac

system=x86_64-linux
cache=${NIX_TOOL_BINARY_CACHE:-https://cache.g7c.us}
static_url=${STATIC_G7C_PUBLIC_URL:-https://static.g7c.us}
recipe=(flake.nix flake.lock)
name_pattern=$tool
case "$tool" in
jfmt)
  recipe+=(mods/jfmt.nix)
  target="formatter.$system"
  fallback=jfmt
  cache=${JFMT_BINARY_CACHE:-$cache}
  ;;
check-doc-links | check-readme-index | check-vale)
  recipe+=(mods/ci-tools.nix mods/hax.nix scripts.nix)
  if [[ $tool == check-vale ]]; then
    recipe+=(mods/final.nix)
  fi
  attribute=${tool//-/_}
  target="lib.ciTools.$system.$attribute"
  ;;
ci_cache)
  recipe+=(mods/ci-tools.nix mods/final.nix mods/hax.nix mods/mk-g7c-binary-release.nix mods/pog/nix.nix pkgs/cli/jix-static.nix pkgs/cli/jix-static.json scripts.nix)
  target="lib.ciTools.$system.ci_cache"
  ;;
nupdate)
  recipe+=(mods/ci-tools.nix mods/final.nix mods/mk-g7c-binary-release.nix mods/pog/nix.nix pkgs/cli/jix-static.nix pkgs/cli/jix-static.json)
  target="lib.ciTools.$system.nupdate"
  name_pattern='nupdate-[0-9][a-zA-Z0-9._+-]*'
  ;;
skopeo)
  recipe+=(mods/ci-tools.nix)
  target="lib.ciTools.$system.skopeo^out"
  name_pattern='skopeo-[0-9][a-zA-Z0-9._+-]*'
  ;;
jix)
  recipe+=(mods/ci-tools.nix mods/mk-g7c-binary-release.nix pkgs/cli/jix-static.nix pkgs/cli/jix-static.json)
  target="lib.ciTools.$system.jix"
  name_pattern='jix-static-[0-9][a-zA-Z0-9._+-]*'
  ;;
*)
  echo "Unknown cached tool: $tool" >&2
  exit 2
  ;;
esac
shift 2

sha256_stream() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$@"
  else
    shasum -a 256 "$@"
  fi
}

detect_host_system() {
  if [[ -n ${SYSTEM:-} ]]; then
    printf '%s\n' "$SYSTEM"
    return 0
  fi
  local os arch
  os=$(uname -s)
  arch=$(uname -m)
  case "$os:$arch" in
  Linux:x86_64) printf 'x86_64-linux\n' ;;
  Linux:aarch64 | Linux:arm64) printf 'aarch64-linux\n' ;;
  Darwin:arm64 | Darwin:aarch64) printf 'aarch64-darwin\n' ;;
  *) return 1 ;;
  esac
}

sri_sha256() {
  local file="$1"
  if command -v nix >/dev/null 2>&1; then
    nix hash file --type sha256 --sri "$file"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import base64, hashlib, sys
h = hashlib.sha256()
with open(sys.argv[1], "rb") as f:
    for chunk in iter(lambda: f.read(1048576), b""):
        h.update(chunk)
print("sha256-" + base64.b64encode(h.digest()).decode("ascii"))' "$file"
  elif command -v openssl >/dev/null 2>&1; then
    printf 'sha256-%s\n' "$(openssl dgst -sha256 -binary "$file" | openssl base64 -A)"
  else
    return 1
  fi
}

restore_jix_static() {
  local manifest_file="pkgs/cli/jix-static.json"
  [[ -f $manifest_file ]] || return 1

  local host_system version expected_hash cache_dir bin_path tmp_bin url actual_hash
  host_system=$(detect_host_system) || return 1
  version=$(jq -er '.version | strings | select(test("^[0-9][0-9A-Za-z._-]*$"))' "$manifest_file") || return 1
  expected_hash=$(jq -er --arg sys "$host_system" '.hashes[$sys] | strings | select(test("^sha256-[A-Za-z0-9+/]{43}=$"))' "$manifest_file") || return 1

  cache_dir="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jix-static-$version-$host_system"
  bin_path="$cache_dir/jix"
  if [[ -x $bin_path ]]; then
    actual_hash=$(sri_sha256 "$bin_path" 2>/dev/null || true)
    if [[ $actual_hash == "$expected_hash" ]]; then
      printf '%s\n' "$bin_path"
      return 0
    fi
  fi

  mkdir -p "$cache_dir"
  tmp_bin=$(mktemp "$cache_dir/.jix.XXXXXX")
  url="${static_url%/}/jix/$version/bin/$host_system/jix"
  if ! curl --fail --location --silent --show-error --retry 3 --connect-timeout 5 --max-time 60 --output "$tmp_bin" "$url"; then
    rm -f -- "$tmp_bin"
    return 1
  fi

  actual_hash=$(sri_sha256 "$tmp_bin") || {
    rm -f -- "$tmp_bin"
    return 1
  }
  if [[ $actual_hash != "$expected_hash" ]]; then
    echo "jix-static hash mismatch for $url: expected $expected_hash, got $actual_hash" >&2
    rm -f -- "$tmp_bin"
    return 1
  fi

  chmod 755 "$tmp_bin"
  mv -f -- "$tmp_bin" "$bin_path"
  printf '%s\n' "$bin_path"
}

checksum=$(
  {
    printf '%s\n' "$system"
    sha256_stream "${recipe[@]}"
    if [[ $tool == check-vale ]]; then
      # The wrapper embeds the tracked custom vocabulary.
      git ls-files --stage -- .github/styles/config
      git ls-files -z -- .github/styles/config | xargs -0 -r sha256sum
    fi
  } | sha256_stream
)
key=${checksum%% *}
object_key="tools/$tool/$system/$key.json"
manifest_url="${static_url%/}/$object_key"

read_pin() {
  curl --fail --silent --connect-timeout 3 --max-time 8 "$manifest_url" |
    jq -er --arg key "$key" --arg system "$system" --arg name "$name_pattern" '
      select(.key == $key and .system == $system)
      | .storePath | strings
      | select(test("^/nix/store/[0-9abcdfghijklmnpqrsvwxyz]{32}-" + $name + "$"))
    '
}

restore() {
  if [[ $tool == jix ]]; then
    if restore_jix_static; then
      return 0
    fi
  fi
  local store_path
  store_path=$(read_pin) &&
    nix copy --from "$cache" "$store_path" >&2 &&
    [[ -x "$store_path/bin/$tool" ]] &&
    printf '%s\n' "$store_path/bin/$tool"
}

verify_closure() {
  nix store verify --refresh --store "$cache" --recursive --no-contents --sigs-needed 1 "$1"
}

case "$operation" in
key)
  printf '%s\n' "$key"
  ;;
restore)
  restore
  ;;
run)
  if executable=$(restore); then
    echo "Using cached $tool for $key"
    exec "$executable" "$@"
  fi
  echo "Using the checkout's $tool for $key"
  run_target="${fallback:-$target}"
  if [[ $tool != jix && $run_target != *^* ]] && jix_bin=$(restore_jix_static 2>/dev/null); then
    exec "$jix_bin" --show-trace run --no-write-lock-file --cache ".#$run_target" -- "$@"
  fi
  exec nix --show-trace run --no-write-lock-file ".#$run_target" -- "$@"
  ;;
publish)
  pin=$(read_pin || true)
  if [[ -n $pin ]] && verify_closure "$pin"; then
    echo "$tool is already published at $manifest_url"
    exit 0
  fi
  if [[ -z $pin ]]; then
    : "${JFMT_ENDPOINT_URL:?Set the R2 endpoint for static.g7c.us}"
    : "${JFMT_ACCESS_KEY_ID:?Set the R2 access key for static.g7c.us}"
    : "${JFMT_SECRET_ACCESS_KEY:?Set the R2 secret key for static.g7c.us}"
  fi

  work_dir=$(mktemp -d)
  trap 'rm -rf -- "$work_dir"' EXIT
  if [[ $target != *^* ]] && jix_bin=$(restore_jix_static 2>/dev/null); then
    store_path=$("$jix_bin" build --no-write-lock-file --out-link "$work_dir/result" --print-out-paths --cache ".#$target")
  else
    store_path=$(nix build --no-write-lock-file --out-link "$work_dir/result" --print-out-paths ".#$target")
  fi
  if [[ -n $pin && $pin != "$store_path" ]]; then
    echo "The published $tool path differs for recipe key $key" >&2
    exit 1
  fi
  if [[ ! -x "$store_path/bin/$tool" ]]; then
    echo "The $tool output is missing its executable" >&2
    exit 1
  fi
  if ci_cache_bin=$(bash "$0" restore ci_cache 2>/dev/null); then
    CI_ARCHIVE_FLAKE=false "$ci_cache_bin" "$store_path"
  elif jix_bin=$(restore_jix_static 2>/dev/null); then
    CI_ARCHIVE_FLAKE=false "$jix_bin" run --no-write-lock-file --cache ".#lib.ciTools.$system.ci_cache" -- "$store_path"
  else
    CI_ARCHIVE_FLAKE=false nix run --no-write-lock-file ".#lib.ciTools.$system.ci_cache" -- "$store_path"
  fi
  verify_closure "$store_path"
  if [[ -n $pin ]]; then
    echo "Restored the cached closure for $manifest_url"
    exit 0
  fi

  manifest="$work_dir/manifest.json"
  jq -n --arg key "$key" --arg system "$system" --arg path "$store_path" --arg rev "$(git rev-parse HEAD)" \
    '{ key: $key, system: $system, storePath: $path, sourceRev: $rev }' >"$manifest"
  AWS_ACCESS_KEY_ID="$JFMT_ACCESS_KEY_ID" \
    AWS_SECRET_ACCESS_KEY="$JFMT_SECRET_ACCESS_KEY" \
    AWS_REGION=auto AWS_REQUEST_CHECKSUM_CALCULATION=when_required AWS_RESPONSE_CHECKSUM_VALIDATION=when_required \
    aws --endpoint-url "$JFMT_ENDPOINT_URL" s3api put-object \
    --bucket "${JFMT_S3_BUCKET:-gemologic-static}" --key "$object_key" \
    --if-none-match '*' --body "$manifest" --content-type application/json \
    --cache-control 'public, max-age=31536000, immutable' >/dev/null
  echo "Published $manifest_url"
  ;;
esac
