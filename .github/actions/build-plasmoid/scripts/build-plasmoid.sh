#!/usr/bin/env bash

# Builds the .plasmoid archive (a zip of the package directory) with the
# version set in its metadata.json.
#
# Environment variables:
#   VERSION      Version of the package (a leading "v" is removed).
#   PACKAGE_DIR  Directory of the package (default: package).
#   OUTPUT_DIR   Directory for the archive (default: dist).
#   NAME         Name of the archive (default: plasma-tempreader).

set -euo pipefail

function fail() {
    echo "ERROR: $*" >&2
    exit 1
}

function main() {
    local version=${VERSION:-}
    local package_dir=${PACKAGE_DIR:-package}
    local output_dir=${OUTPUT_DIR:-dist}
    local name=${NAME:-plasma-tempreader}
    local semver='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?$'

    version=${version#v}

    [[ -n $version ]] || fail 'The VERSION variable is required.'
    [[ $version =~ $semver ]] || fail "Invalid version '$version'."
    [[ -f $package_dir/metadata.json ]] || fail "No metadata.json in '$package_dir'."

    local tmp
    tmp=$(mktemp --directory)
    # shellcheck disable=SC2064
    trap "rm --recursive --force '$tmp'" EXIT

    cp --recursive "$package_dir/." "$tmp/"
    jq --arg version "$version" '.KPlugin.Version = $version' "$package_dir/metadata.json" > "$tmp/metadata.json"

    mkdir --parents "$output_dir"

    local file
    file="$(realpath "$output_dir")/$name-$version.plasmoid"
    rm --force "$file"

    (cd "$tmp" && zip --quiet --recurse-paths -X "$file" .)

    echo "Built $file"

    if [[ -n ${GITHUB_OUTPUT:-} ]]; then
        echo "file=$file" >> "$GITHUB_OUTPUT"
    fi
}

main "$@"
