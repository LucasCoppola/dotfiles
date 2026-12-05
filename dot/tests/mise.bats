#!/usr/bin/env bats
# One owner per command: wrappers and shims count as what they run; a system
# copy other packages require is reported, not counted.

load test-helpers

setup() {
    dot_test_setup
    TOOLS="$TEST_ROOT/tools" STUBS="$TEST_ROOT/bin" SYS="$TEST_ROOT/usr/bin"
    SHIMS="$HOME/.local/share/mise/shims" INSTALLS="$HOME/.local/share/mise/installs"
    DISPATCHERS="$HOME/.local/state/omarchy/agent-accounts/bin" CARGO="$HOME/.cargo/bin"
    mkdir -p "$TOOLS" "$STUBS" "$SYS" "$SHIMS" "$INSTALLS" "$DISPATCHERS" "$CARGO"
    local tool
    for tool in bash env uname dirname basename readlink cat sed tr; do
        ln -s "$(command -v "$tool")" "$TOOLS/$tool"
    done
    # mise: doctor passes; `which` answers from $TEST_ROOT/mise-which ("cmd path" lines).
    cat >"$STUBS/mise" <<'STUB'
#!/bin/sh
case "$1" in
    doctor) exit 0 ;;
    which) [ "$MISE_AUTO_INSTALL" = 0 ] || { echo "auto install not disabled" >&2; exit 3; }
           while read -r c p; do [ "$c" = "$2" ] && { echo "$p"; exit 0; }; done <"$TEST_ROOT/mise-which"
           exit 1 ;;
esac
exit 2
STUB
    # pacman: files in $TEST_ROOT/pacman-owners ("path package" lines), dependents
    # in $TEST_ROOT/pacman-required ("package dep..." lines).
    cat >"$STUBS/pacman" <<'STUB'
#!/bin/sh
case "$1" in
    -Qqo) while read -r f p; do [ "$f" = "$2" ] && { echo "$p"; exit 0; }; done <"$TEST_ROOT/pacman-owners"; exit 1 ;;
    -Qi) deps=None
         while read -r p d; do [ "$p" = "$2" ] && deps="$d"; done <"$TEST_ROOT/pacman-required"
         printf 'Name            : %s\nRequired By     : %s\nOptional For    : None\n' "$2" "$deps" ;;
esac
STUB
    : >"$TEST_ROOT/mise-which"
    : >"$TEST_ROOT/pacman-owners"
    : >"$TEST_ROOT/pacman-required"
    chmod +x "$STUBS/mise" "$STUBS/pacman"
    export TEST_ROOT
    FIXTURE_PATH="$STUBS:$CARGO:$SHIMS:$DISPATCHERS:$SYS:$TOOLS"
}

# Run the check with only the fixture dirs on PATH, so the machine's own
# installs don't leak in.
mise_doctor() {
    PATH="$FIXTURE_PATH" "$DOT_REPO/dot/bin/dot" doctor --only mise </dev/null
}

teardown() { dot_test_teardown; }

executable() {
    mkdir -p "$(dirname "$1")"
    printf '#!/bin/sh\n# %s\n' "$1" >"$1"
    chmod +x "$1"
}

# A shim is a symlink to the mise binary, like the real ones.
shim() { ln -s "$TEST_ROOT/bin/mise" "$SHIMS/$1"; }

dispatcher() {
    printf '#!/bin/bash\nexec omarchy-agent-account-exec %s "$@"\n' "$1" >"$DISPATCHERS/$1"
    chmod +x "$DISPATCHERS/$1"
}

rustup_proxies() {
    executable "$CARGO/rustup"
    ln -s rustup "$CARGO/cargo"
    ln -s rustup "$CARGO/rustc"
    printf 'cargo %s\nrustc %s\n' "$CARGO/cargo" "$CARGO/rustc" >>"$TEST_ROOT/mise-which"
    shim cargo
    shim rustc
}

@test "rustup reached directly and through a mise shim counts once" {
    rustup_proxies
    run mise_doctor
    [ "$status" -eq 0 ]
    [[ "$output" == *"no conflicting command installs"* ]]
}

@test "a rustup proxy hard-linked rather than symlinked counts once" {
    executable "$CARGO/rustup"
    ln "$CARGO/rustup" "$CARGO/cargo"
    printf 'cargo %s\n' "$CARGO/rustup" >>"$TEST_ROOT/mise-which"
    shim cargo
    run mise_doctor
    [ "$status" -eq 0 ]
}

@test "a second Rust install beside rustup still counts" {
    rustup_proxies
    executable "$SYS/cargo"
    run mise_doctor
    [ "$status" -eq 1 ]
    [[ "$output" == *"cargo is installed 2 times: $CARGO/rustup $SYS/cargo"* ]]
}

@test "an Omarchy account dispatcher in front of one CLI counts once" {
    executable "$INSTALLS/claude/latest/claude"
    printf 'claude %s\n' "$INSTALLS/claude/latest/claude" >>"$TEST_ROOT/mise-which"
    shim claude
    dispatcher claude
    run mise_doctor
    [ "$status" -eq 0 ]
}

@test "a dispatcher doesn't hide a second real CLI" {
    executable "$INSTALLS/codex/latest/bin/codex"
    printf 'codex %s\n' "$INSTALLS/codex/latest/bin/codex" >>"$TEST_ROOT/mise-which"
    shim codex
    dispatcher codex
    executable "$SYS/codex"
    run mise_doctor
    [ "$status" -eq 1 ]
    [[ "$output" == *"codex is installed 2 times: mise $SYS/codex"* ]]
}

@test "any other wrapper in the dispatcher directory counts as an install" {
    executable "$INSTALLS/claude/latest/claude"
    printf 'claude %s\n' "$INSTALLS/claude/latest/claude" >>"$TEST_ROOT/mise-which"
    shim claude
    printf '#!/bin/bash\nexec /opt/other/claude "$@"\n' >"$DISPATCHERS/claude"
    chmod +x "$DISPATCHERS/claude"
    run mise_doctor
    [ "$status" -eq 1 ]
    [[ "$output" == *"claude is installed 2 times"* ]]
}

@test "a system copy other packages require is reported, not counted" {
    executable "$INSTALLS/node/26/bin/node"
    printf 'node %s\n' "$INSTALLS/node/26/bin/node" >>"$TEST_ROOT/mise-which"
    shim node
    executable "$SYS/node"
    printf '%s nodejs\n' "$SYS/node" >>"$TEST_ROOT/pacman-owners"
    printf 'nodejs playwright-cli  yt-dlp\n' >>"$TEST_ROOT/pacman-required"
    run mise_doctor
    [ "$status" -eq 0 ]
    [[ "$output" == *"node: $SYS/node stays, nodejs is required by playwright-cli yt-dlp"* ]]
    [[ "$output" != *"node is installed"* ]]
}

@test "a system copy nothing requires is a duplicate" {
    executable "$INSTALLS/pi/latest/pi/pi"
    printf 'pi %s\n' "$INSTALLS/pi/latest/pi/pi" >>"$TEST_ROOT/mise-which"
    shim pi
    executable "$SYS/pi"
    printf '%s pi-coding-agent\n' "$SYS/pi" >>"$TEST_ROOT/pacman-owners"
    run mise_doctor
    [ "$status" -eq 1 ]
    [[ "$output" == *"pi is installed 2 times: mise $SYS/pi"* ]]
}

@test "on macOS every system copy counts" {
    export DOT_OS=macos
    rm "$STUBS/pacman"
    executable "$INSTALLS/node/26/bin/node"
    printf 'node %s\n' "$INSTALLS/node/26/bin/node" >>"$TEST_ROOT/mise-which"
    shim node
    executable "$SYS/node"
    run mise_doctor
    [ "$status" -eq 1 ]
    [[ "$output" == *"node is installed 2 times: mise $SYS/node"* ]]
}

@test "a shim mise can't resolve still counts as mise" {
    shim gh
    executable "$SYS/gh"
    run mise_doctor
    [ "$status" -eq 1 ]
    [[ "$output" == *"gh is installed 2 times: mise $SYS/gh"* ]]
}
