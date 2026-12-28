# This overlay allows me to load the custom packages I've built in my [pkgs/](../pkgs/) directory
final: prev:
let
  inherit (builtins) pathExists readDir;
  inherit (prev.lib) callPackageWith escapeShellArg getExe hasSuffix listToAttrs optionalString pathIsDirectory removeSuffix;
  inherit (prev.lib.attrsets) collect mapAttrs;
  inherit (prev.pkgs) callPackage;
  mkGitHubReleaseUpdater =
    { pname
    , owner
    , repo
    , dataFile
    , assets
    , tagPrefix ? "v"
    , includeSource ? false
    }:
    getExe (final.writeShellApplication {
      name = "update-${pname}";
      runtimeInputs = with final; [
        coreutils
        curl
        jq
        nix
      ];
      text = ''
        set -euo pipefail

        data_file=${escapeShellArg dataFile}
        if [[ ! -f "$data_file" ]]; then
          echo "run this updater from the repository root" >&2
          exit 1
        fi

        release_file="$(mktemp)"
        assets_file="$(mktemp)"
        candidate="$(mktemp "$(dirname "$data_file")/.${pname}.json.XXXXXX")"
        cleanup() {
          rm -f -- "$release_file" "$assets_file"
          if [[ -n "$candidate" ]]; then
            rm -f -- "$candidate"
          fi
        }
        trap cleanup EXIT

        curl_args=(
          --fail
          --location
          --silent
          --show-error
          --retry 3
          --header "Accept: application/vnd.github+json"
        )
        if [[ -n "''${GITHUB_TOKEN:-}" ]]; then
          curl_args+=(--header "Authorization: Bearer $GITHUB_TOKEN")
        fi
        curl "''${curl_args[@]}" \
          --output "$release_file" \
          ${escapeShellArg "https://api.github.com/repos/${owner}/${repo}/releases/latest"}

        tag="$(jq -er '.tag_name | select(type == "string" and length > 0)' "$release_file")"
        tag_prefix=${escapeShellArg tagPrefix}
        if [[ -n "$tag_prefix" && "$tag" != "$tag_prefix"* ]]; then
          echo "release tag $tag does not start with expected prefix $tag_prefix" >&2
          exit 1
        fi
        version="''${tag#"$tag_prefix"}"
        if [[ ! "$version" =~ ^[0-9][0-9A-Za-z._-]*$ ]]; then
          echo "invalid release version: $version" >&2
          exit 1
        fi

        # asset names may contain {version}, for releases that name
        # their archives after it
        jq -er --arg version "$version" --argjson expected ${escapeShellArg (builtins.toJSON assets)} '
          . as $release |
          $expected | to_entries[] |
          .key as $system |
          (.value | gsub("\\{version\\}"; $version)) as $name |
          [$release.assets[] | select(.name == $name)] as $matches |
          if ($matches | length) != 1 then
            error("expected exactly one release asset named \($name), found \($matches | length)")
          elif ($matches[0].digest | type) != "string" then
            error("release asset \($name) has no digest")
          elif ($matches[0].digest | test("^sha256:[0-9a-f]{64}$") | not) then
            error("release asset \($name) has an invalid SHA-256 digest")
          else
            [$system, $name, $matches[0].digest] | @tsv
          end
        ' "$release_file" > "$assets_file"

        candidate_json="$(jq -cn --arg version "$version" '{version: $version, artifacts: {}}')"
        while IFS=$'\t' read -r system asset_name digest; do
          sha256="$(nix hash convert --hash-algo sha256 --to sri "$digest")"
          candidate_json="$(
            jq -cn \
              --argjson current "$candidate_json" \
              --arg system "$system" \
              --arg asset_name "$asset_name" \
              --arg sha256 "$sha256" \
              '$current | .artifacts[$system] = {name: $asset_name, sha256: $sha256}'
          )"
        done < "$assets_file"
      '' + optionalString includeSource ''
        current_version="$(jq -r '.version // empty' "$data_file")"
        current_source_sha256="$(jq -r '.source.sha256 // empty' "$data_file")"
        if [[ "$current_version" == "$version" && "$current_source_sha256" =~ ^sha256-[A-Za-z0-9+/=]+$ ]]; then
          source_sha256="$current_source_sha256"
        else
          source_sha256="$(
            nix --extra-experimental-features nix-command store prefetch-file \
              --unpack --json --hash-type sha256 \
              ${escapeShellArg "https://github.com/${owner}/${repo}/archive/refs/tags/"}"$tag.tar.gz" |
              jq -er '.hash'
          )"
        fi
        candidate_json="$(
          jq -cn \
            --argjson current "$candidate_json" \
            --arg sha256 "$source_sha256" \
            '$current | .source = {sha256: $sha256}'
        )"
      '' + ''
        printf '%s\n' "$candidate_json" | jq --sort-keys '.' > "$candidate"

        chmod --reference="$data_file" "$candidate"
        if cmp --silent "$data_file" "$candidate"; then
          echo "${pname} is already current at $version"
          exit 0
        fi

        mv -- "$candidate" "$data_file"
        candidate=""
        echo "updated ${pname} to $version"
      '';
    });
  _custom = p:
    if hasSuffix ".nix" p || pathExists (p + "/default.nix")
    then { name = removeSuffix ".nix" (baseNameOf (toString p)); value = p; __stop = true; }
    else
      if pathIsDirectory p
      then mapAttrs (p': _: _custom (p + "/${p'}")) (readDir p)
      else null;
  sources = collect (x: x.__stop or false) (_custom ../pkgs);
  byName = builtins.groupBy (source: source.name) sources;
  duplicates = prev.lib.filterAttrs (_: entries: builtins.length entries > 1) byName;
  sourcePath = { value, ... }:
    if pathIsDirectory value then "${toString value}/default.nix" else toString value;
  customSources =
    if duplicates == { }
    then listToAttrs sources
    else
      let name = builtins.head (builtins.attrNames duplicates);
      in throw "Duplicate package name '${name}': ${builtins.concatStringsSep ", " (map sourcePath duplicates.${name})}";
  mkG7cBinaryRelease = callPackage ./mk-g7c-binary-release.nix { };
  customCallPackage = callPackageWith (final // { inherit mkG7cBinaryRelease; });
  custom = mapAttrs (_: p: customCallPackage p { }) customSources;
in
{
  __j_package_sources = customSources;
  inherit custom mkGitHubReleaseUpdater;
} // custom
