#!/usr/bin/env bats
# macOS settings: one conf file per domain, written only when they differ.

load test-helpers

setup() {
    dot_test_setup
    export DOT_OS=macos
    mkdir -p "$TEST_ROOT/bin"
    # A fake `defaults` that keeps values in a file: "domain key=value" per line.
    cat >"$TEST_ROOT/bin/defaults" <<'STUB'
#!/bin/sh
store="$TEST_ROOT/defaults-store"; touch "$store"
case "$1" in
    read) v="$(grep "^$2 $3=" "$store" | cut -d= -f2-)"; [ -n "$v" ] && printf '%s\n' "$v" ;;
    write) printf '%s\n' "$*" >>"$TEST_ROOT/defaults-writes"
           case "$5" in true) v=1 ;; false) v=0 ;; *) v="$5" ;; esac
           grep -v "^$2 $3=" "$store" >"$store.tmp"; printf '%s %s=%s\n' "$2" "$3" "$v" >>"$store.tmp"; mv "$store.tmp" "$store" ;;
esac
STUB
    chmod +x "$TEST_ROOT/bin/defaults"
    export PATH="$TEST_ROOT/bin:$PATH" TEST_ROOT
    repo_file home/macos/.config/macos-defaults/com.superlogical.rex.conf "# comment
Workspace.terminalFontName   string  GeistMono Nerd Font
Workspace.usesPaneGlass      bool    false"
    repo_file home/macos/.config/macos-defaults/com.apple.dock.conf "autohide  bool  true"
}

teardown() {
    [ -z "${PLIST_DOMAIN:-}" ] || /usr/bin/defaults delete "$PLIST_DOMAIN" 2>/dev/null || true
    dot_test_teardown
}

@test "writes each file to its domain once, keeping values with spaces" {
    run dot update --only macos_defaults
    [ "$status" -eq 0 ]
    grep -qx "write com.superlogical.rex Workspace.terminalFontName -string GeistMono Nerd Font" "$TEST_ROOT/defaults-writes"
    grep -qx "write com.superlogical.rex Workspace.usesPaneGlass -bool false" "$TEST_ROOT/defaults-writes"
    grep -qx "write com.apple.dock autohide -bool true" "$TEST_ROOT/defaults-writes"
    [[ "$output" == *"Relaunch the app for com.superlogical.rex"* ]]
    [[ "$output" == *"Log out and back in"* ]]
    rm "$TEST_ROOT/defaults-writes"
    run dot update --only macos_defaults
    [ "$status" -eq 0 ]
    [ ! -e "$TEST_ROOT/defaults-writes" ]
    [[ "$output" == *"up to date"* ]]
}

@test "doctor reports drift without failing" {
    printf 'com.superlogical.rex Workspace.usesPaneGlass=1\n' >"$TEST_ROOT/defaults-store"
    run dot doctor --only macos_defaults
    [ "$status" -eq 0 ]
    [[ "$output" == *"com.superlogical.rex: Workspace.usesPaneGlass is '1'"* ]]
}

# Real `defaults` and plutil on a throwaway domain: needs macOS.
@test "plist values (data, arrays) are written once and compared in full" {
    command -v plutil >/dev/null || skip "needs macOS plutil"
    rm "$TEST_ROOT/bin/defaults" "$DOT_REPO"/home/macos/.config/macos-defaults/*.conf
    PLIST_DOMAIN="dev.dot.test.$$"
    local domain="$PLIST_DOMAIN"
    repo_file "home/macos/.config/macos-defaults/$domain.conf" "blob  plist  <data>aGVsbG8=</data>
ids   plist  <array><string>a</string></array>"
    run dot update --only macos_defaults
    [ "$status" -eq 0 ]
    [ "$(defaults read-type "$domain" blob)" = "Type is data" ]
    run dot update --only macos_defaults
    [[ "$output" == *"up to date"* ]]
    # "hellp" vs "hello": a byte change that a truncated `defaults read` could miss.
    defaults write "$domain" blob '<data>aGVsbHA=</data>'
    run dot doctor --only macos_defaults
    [[ "$output" == *"$domain: blob differs"* ]]
}
