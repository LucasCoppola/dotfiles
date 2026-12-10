#!/usr/bin/env bats
# Skills are committed: a plain `dot update` keeps the versions the repo pins,
# and only `dot update --skills` fetches newer ones from upstream.

load test-helpers

setup() {
    dot_test_setup
    mkdir -p "$TEST_ROOT/bin"
    printf '#!/bin/sh\nprintf "%%s\\n" "$*" >"$TEST_ROOT/npx-called"\n' >"$TEST_ROOT/bin/npx"
    printf '#!/bin/sh\nexit 0\n' >"$TEST_ROOT/bin/pi"
    chmod +x "$TEST_ROOT/bin/npx" "$TEST_ROOT/bin/pi"
    git -C "$DOT_REPO" init -q
    export TEST_ROOT PATH="$TEST_ROOT/bin:$PATH"
}

teardown() { dot_test_teardown; }

@test "plain update keeps the committed skills and says how to fetch newer ones" {
    run dot update --only agents
    [ "$status" -eq 0 ]
    [ ! -e "$TEST_ROOT/npx-called" ]
    [[ "$output" == *"dot update --skills"* ]]
}

@test "update --skills fetches newer skills" {
    run dot update --skills --only agents
    [ "$status" -eq 0 ]
    [ "$(cat "$TEST_ROOT/npx-called")" = "--yes skills@latest update -g" ]
}

@test "update --skills --dry-run prints the skill update without running it" {
    run dot update --skills --dry-run --only agents
    [ "$status" -eq 0 ]
    [[ "$output" == *"would run: env DO_NOT_TRACK=1 npx --yes skills@latest update -g"* ]]
    [ ! -e "$TEST_ROOT/npx-called" ]
}

@test "--skills is refused outside update" {
    run dot doctor --skills --only agents
    [ "$status" -eq 2 ]
    [[ "$output" == *"--skills only works with update"* ]]
}

@test "--skills is refused when --only leaves out agents" {
    run dot update --skills --only nvim
    [ "$status" -eq 2 ]
    [[ "$output" == *"--skills needs the agents component"* ]]
    [ ! -e "$TEST_ROOT/npx-called" ]
}
