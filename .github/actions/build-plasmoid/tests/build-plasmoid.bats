#!/usr/bin/env bats

function setup() {
    SCRIPT="$BATS_TEST_DIRNAME/../scripts/build-plasmoid.sh"

    cd "$BATS_TEST_TMPDIR" || exit

    mkdir --parents package/contents/ui
    echo '{"KPlugin": {"Id": "test", "Version": "0.0.0"}}' > package/metadata.json
    echo 'Item {}' > package/contents/ui/main.qml

    export GITHUB_OUTPUT="$BATS_TEST_TMPDIR/output"
}

@test 'fails without the VERSION variable' {
    run "$SCRIPT"

    [[ $status -eq 1 ]]
    [[ $output == *'VERSION variable is required'* ]]
}

@test 'fails with an invalid version' {
    VERSION=1.2 run "$SCRIPT"

    [[ $status -eq 1 ]]
    [[ $output == *"Invalid version '1.2'"* ]]
}

@test 'fails without the package metadata' {
    VERSION=1.0.0 PACKAGE_DIR=missing run "$SCRIPT"

    [[ $status -eq 1 ]]
    [[ $output == *'No metadata.json'* ]]
}

@test 'builds the archive with the version' {
    VERSION=v2.1.0 run "$SCRIPT"

    [[ $status -eq 0 ]]
    [[ -f dist/plasma-tempreader-2.1.0.plasmoid ]]
    [[ $(unzip -p dist/plasma-tempreader-2.1.0.plasmoid metadata.json | jq --raw-output .KPlugin.Version) == '2.1.0' ]]
    [[ $(unzip -p dist/plasma-tempreader-2.1.0.plasmoid contents/ui/main.qml) == 'Item {}' ]]
    [[ $(cat "$GITHUB_OUTPUT") == "file=$BATS_TEST_TMPDIR/dist/plasma-tempreader-2.1.0.plasmoid" ]]
}

@test 'keeps the source package unchanged' {
    VERSION=1.0.0-pr.3 run "$SCRIPT"

    [[ $status -eq 0 ]]
    [[ -f dist/plasma-tempreader-1.0.0-pr.3.plasmoid ]]
    [[ $(jq --raw-output .KPlugin.Version package/metadata.json) == '0.0.0' ]]
}
