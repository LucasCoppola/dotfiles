#!/usr/bin/env bats
# A dry run may inspect local prerequisites, but doesn't run network probes.

load test-helpers

setup() {
    dot_test_setup
    mkdir -p "$TEST_ROOT/bin"
    export TEST_ROOT PATH="$TEST_ROOT/bin:$PATH"
}

teardown() { dot_test_teardown; }

@test "agent install dry run prints the update without running Pi or checking Claude auth" {
    local tool
    for tool in pi claude; do
        printf '#!/bin/sh\nprintf "%%s\\n" "$*" >"$TEST_ROOT/%s-called"\n' "$tool" >"$TEST_ROOT/bin/$tool"
        chmod +x "$TEST_ROOT/bin/$tool"
    done
    run dot init --dry-run --only agents
    [ "$status" -eq 0 ]
    [[ "$output" == *"would run: pi update --extensions"* ]]
    [ ! -e "$TEST_ROOT/pi-called" ]
    [ ! -e "$TEST_ROOT/claude-called" ]
}

# Load before narrowing PATH so these tests don't depend on whether the runner
# has Homebrew in its usual location.
homebrew_dry_run() {
    export DOT_OS=macos
    . "$DOT_REPO/dot/lib/dot-lib.sh"
    PATH="$TEST_ROOT/bin" dot_main init --dry-run --only package_manager
}

@test "Homebrew install dry run doesn't download the installer" {
    printf '#!/bin/sh\nexit 0\n' >"$TEST_ROOT/bin/xcode-select"
    printf '#!/bin/sh\n: >"$TEST_ROOT/curl-called"\nexit 1\n' >"$TEST_ROOT/bin/curl"
    chmod +x "$TEST_ROOT/bin/xcode-select" "$TEST_ROOT/bin/curl"
    run homebrew_dry_run
    [ "$status" -eq 0 ]
    [[ "$output" == *"would download and run the Homebrew installer"* ]]
    [ ! -e "$TEST_ROOT/curl-called" ]
}
