#!/usr/bin/env bats
# Package lists: parsing, and what doctor reports as missing or untracked.

load test-helpers

setup() {
    dot_test_setup
    mkdir -p "$DOT_REPO/packages" "$TEST_ROOT/bin"
    printf '# header\n\nzsh\nghostty   # terminal\n' >"$DOT_REPO/packages/arch.txt"
    printf 'linux\n' >"$DOT_REPO/packages/arch.ignore.txt"
    printf 'git\n# comment\n' >"$TEST_ROOT/omarchy/omarchy-base.packages"
    # Fake pacman: -Qq lists everything installed, -Qqe the explicit ones.
    cat >"$TEST_ROOT/bin/pacman" <<'FAKE'
#!/bin/sh
if [ "$1" = "${FAIL_PACMAN_QUERY:-}" ]; then
    printf 'zsh\n' # A failed query might have already printed some results.
    printf 'pacman: cannot read the package database\n' >&2
    exit 1
fi
case "$1" in
    -Qq) printf 'zsh\ngit\nlinux\nlazydocker\nlibfoo\n' ;;
    -Qqe) printf 'zsh\ngit\nlinux\nlazydocker\n' ;;
esac
FAKE
    printf '#!/bin/sh\nprintf "%%s\\n" "$@" >"$TEST_ROOT/yay-args"\n' >"$TEST_ROOT/bin/yay"
    chmod +x "$TEST_ROOT/bin/pacman" "$TEST_ROOT/bin/yay"
    export PATH="$TEST_ROOT/bin:$PATH" TEST_ROOT
    # shellcheck source=../lib/dot-lib.sh
    . "$DOT_REPO/dot/lib/dot-lib.sh"
}

teardown() { dot_test_teardown; }

@test "list files drop comments and blank lines" {
    run package_list_read "$DOT_REPO/packages/arch.txt"
    [ "$output" = $'zsh\nghostty' ]
}

@test "missing: listed but not installed" {
    run package_arch_missing
    [ "$output" = ghostty ]
}

@test "untracked: explicit installs in no list, Omarchy's and ignored skipped" {
    run package_arch_untracked
    [ "$output" = lazydocker ]
}

@test "package install passes only missing packages to yay" {
    run dot init --only packages
    [ "$status" -eq 0 ]
    [ "$(tail -1 "$TEST_ROOT/yay-args")" = ghostty ]
}

@test "package install and update do not call yay when pacman fails" {
    export FAIL_PACMAN_QUERY=-Qq
    local phase
    for phase in init update; do
        run dot "$phase" --only packages
        [ "$status" -eq 1 ]
        [[ "$output" == *"could not list installed packages"* ]]
        [ ! -e "$TEST_ROOT/yay-args" ]
    done
}

@test "doctor does not report an empty package list healthy after a failed query" {
    export FAIL_PACMAN_QUERY=-Qq
    : >"$DOT_REPO/packages/arch.txt"
    run dot doctor --only packages
    [ "$status" -eq 1 ]
    [[ "$output" == *"could not list installed packages"* ]]
    [[ "$output" != *"every listed package is installed"* ]]
}

@test "doctor reports failure to list explicit packages separately" {
    export FAIL_PACMAN_QUERY=-Qqe
    printf 'zsh\n' >"$DOT_REPO/packages/arch.txt"
    run dot doctor --only packages
    [ "$status" -eq 1 ]
    [[ "$output" == *"could not list explicitly installed packages"* ]]
    [[ "$output" != *"every listed package is installed"* ]]
}

@test "when installing together fails, the rest still installs one by one" {
    printf 'zsh\nghostty\nbogus\nfzf\n' >"$DOT_REPO/packages/arch.txt"
    # Fake yay: fails when asked for bogus, logs every package it installs.
    cat >"$TEST_ROOT/bin/yay" <<'FAKE'
#!/bin/sh
for arg; do [ "$arg" = bogus ] && exit 1; done
for arg; do case "$arg" in -*) ;; *) echo "$arg" >>"$TEST_ROOT/installed" ;; esac; done
FAKE
    run dot init --only packages
    [ "$status" -eq 1 ]
    [[ "$output" == *"could not install: bogus"* ]]
    [ "$(LC_ALL=C sort "$TEST_ROOT/installed" | tr '\n' ' ')" = "fzf ghostty " ]
}

@test "when nothing installs at all, the machine is blamed, not the names" {
    printf 'zsh\nghostty\nfzf\n' >"$DOT_REPO/packages/arch.txt"
    printf '#!/bin/sh\nexit 1\n' >"$TEST_ROOT/bin/yay"
    run dot init --only packages
    [ "$status" -eq 1 ]
    [[ "$output" == *"could not install any of them"* ]]
    [[ "$output" != *"renamed"* ]]
}
