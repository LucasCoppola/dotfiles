#!/usr/bin/env bats
# Rex app settings: written only when they differ, values with spaces kept whole.

load test-helpers

setup() {
    dot_test_setup
    export DOT_OS=macos
    mkdir -p "$TEST_ROOT/bin"
    # A fake `defaults` that keeps values in a file: "key=value" per line.
    cat >"$TEST_ROOT/bin/defaults" <<'STUB'
#!/bin/sh
store="$TEST_ROOT/defaults-store"; touch "$store"
case "$1" in
    read) v="$(grep "^$3=" "$store" | cut -d= -f2-)"; [ -n "$v" ] && printf '%s\n' "$v" ;;
    write) printf '%s\n' "$*" >>"$TEST_ROOT/defaults-writes"
           case "$5" in true) v=1 ;; false) v=0 ;; *) v="$5" ;; esac
           grep -v "^$3=" "$store" >"$store.tmp"; printf '%s=%s\n' "$3" "$v" >>"$store.tmp"; mv "$store.tmp" "$store" ;;
esac
STUB
    chmod +x "$TEST_ROOT/bin/defaults"
    export PATH="$TEST_ROOT/bin:$PATH" TEST_ROOT
    repo_file home/macos/.config/rex/macos-defaults.conf "# comment
Workspace.terminalFontName   string  GeistMono Nerd Font
Workspace.usesPaneGlass      bool    false"
}

teardown() { dot_test_teardown; }

@test "writes settings once, keeping values with spaces" {
    run dot update --only rex
    [ "$status" -eq 0 ]
    grep -qx "write com.superlogical.rex Workspace.terminalFontName -string GeistMono Nerd Font" "$TEST_ROOT/defaults-writes"
    grep -qx "write com.superlogical.rex Workspace.usesPaneGlass -bool false" "$TEST_ROOT/defaults-writes"
    rm "$TEST_ROOT/defaults-writes"
    run dot update --only rex
    [ "$status" -eq 0 ]
    [ ! -e "$TEST_ROOT/defaults-writes" ]
    [[ "$output" == *"up to date"* ]]
}

@test "doctor reports drift without failing" {
    printf 'Workspace.usesPaneGlass=1\n' >"$TEST_ROOT/defaults-store"
    run dot doctor --only rex
    [ "$status" -eq 0 ]
    [[ "$output" == *"Workspace.usesPaneGlass is '1'"* ]]
}
