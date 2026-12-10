#!/usr/bin/env bats
# zsh plugins: dot owns the clones, so it repairs them instead of failing.

load test-helpers

setup() {
    dot_test_setup
    export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
    git init -q -b main "$TEST_ROOT/upstream"
    echo v1 >"$TEST_ROOT/upstream/plugin.zsh"
    git -C "$TEST_ROOT/upstream" add -A
    git -C "$TEST_ROOT/upstream" commit -qm v1
    PLUGIN="$TEST_ROOT/plugins/plugin"
    git clone -q --depth 1 "file://$TEST_ROOT/upstream" "$PLUGIN"
    # shellcheck source=../lib/dot-lib.sh
    . "$DOT_REPO/dot/lib/dot-lib.sh"
}

teardown() { dot_test_teardown; }

@test "a plugin updates by fast-forward" {
    echo v2 >"$TEST_ROOT/upstream/plugin.zsh"
    git -C "$TEST_ROOT/upstream" commit -qam v2
    run zsh_update_plugin "$PLUGIN"
    [ "$status" -eq 0 ]
    [ "$(cat "$PLUGIN/plugin.zsh")" = v2 ]
}

@test "a plugin whose upstream rewrote history is reset to it" {
    echo rewritten >"$TEST_ROOT/upstream/plugin.zsh"
    git -C "$TEST_ROOT/upstream" commit -q --amend -am rewritten
    echo local >"$PLUGIN/plugin.zsh"
    git -C "$PLUGIN" commit -qam local
    run zsh_update_plugin "$PLUGIN"
    [ "$status" -eq 0 ]
    [[ "$output" == *"resetting it to upstream"* ]]
    [ "$(cat "$PLUGIN/plugin.zsh")" = rewritten ]
}

@test "a plugin folder that isn't a clone is cloned again" {
    rm -rf "$PLUGIN/.git"
    # Dry run: the real clone needs GitHub.
    DOT_DRY_RUN=1
    run zsh_clone_plugin owner/plugin "$PLUGIN"
    [[ "$output" == *"not a git clone"* ]]
    [[ "$output" == *"would run: rm -rf $PLUGIN"* ]]
    [[ "$output" == *"would run: git clone --quiet --depth 1 https://github.com/owner/plugin.git $PLUGIN"* ]]
}
