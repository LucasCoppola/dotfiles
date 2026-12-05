# mise: development runtimes and selected CLIs from home/.config/mise/config.toml.
# dot update installs missing requests; it doesn't run mise upgrade.
# shellcheck shell=bash

# Commands to check for competing providers on PATH.
DOT_SINGLE_OWNER_COMMANDS="node npm pnpm bun go cargo rustc gh pi claude codex plannotator kiro-cli nvim"

component_mise_install() {
    if ! command_exists mise; then
        if on_os linux; then
            print_fail "mise not found; Omarchy ships it"
            return 1
        fi
        run_or_print brew install mise || return 1
    fi
    mise_in_host_context run_or_print mise install --yes
}

component_mise_update() { component_mise_install; }

# On Omarchy, do not load the caller's project config for host setup or
# diagnostics. Inherit PATH so doctor still sees what the caller would find.
mise_in_host_context() (
    if on_os linux; then cd -P -- "$HOME" || return 1; fi
    "$@"
)

component_mise_check() {
    local problems=0 cmd commands="$DOT_SINGLE_OWNER_COMMANDS"
    if on_os linux; then commands="$commands playwright-cli"; fi
    if ! command_exists mise; then
        print_fail "mise is not installed"
        return 1
    fi
    if mise_in_host_context mise doctor >/dev/null 2>&1; then
        print_ok "mise doctor reports no problems"
    else
        print_fail "mise doctor found problems; run \`mise doctor\`"
        problems=1
    fi
    for cmd in $commands; do
        mise_check_single_owner "$cmd" || problems=1
    done
    [ "$problems" = 0 ] && print_ok "no conflicting command installs"
    return "$problems"
}

# Fail when distinct installs of a command are on PATH. System Node required
# by other packages can coexist with mise Node; report it without failing.
mise_check_single_owner() {
    local cmd="$1" path owner count=0 counted="" dependents check_node_dependencies=0
    local first_on_path="" first_provider="" shadowing_shim="" problems=0
    set -- # Keep each owner as one argument, even if its path contains spaces.
    while IFS= read -r path; do
        [ -n "$first_on_path" ] || first_on_path="$path"
        if owner="$(mise_command_owner "$cmd" "$path")"; then
            [ -n "$first_provider" ] || first_provider="$path"
            mise_owner_listed "$owner" "$@" || set -- "$@" "$owner"
        elif [ "$?" = 2 ] && [ -z "$first_provider" ] && [ -z "$shadowing_shim" ]; then
            shadowing_shim="$path"
        fi
    done < <(type -aP "$cmd" 2>/dev/null)
    if [ -n "$shadowing_shim" ] && [ -n "$first_provider" ]; then
        print_fail "$cmd: unresolved mise shim $shadowing_shim shadows $first_provider on PATH; mise found no executable from $HOME"
        problems=1
    fi
    [ $# -le 1 ] && return "$problems"
    if [ "$cmd" = node ] && on_os linux && mise_owner_listed mise "$@"; then
        check_node_dependencies=1
    fi
    for owner in "$@"; do
        if [ "$check_node_dependencies" = 1 ] && [ "$owner" != mise ] &&
            dependents="$(mise_system_dependents "$owner")"; then
            print_info "$cmd: $owner stays, $dependents (not counted as a duplicate)"
        else
            count=$((count + 1))
            counted="$counted $owner"
        fi
    done
    [ "$count" -le 1 ] && return "$problems"
    if on_os linux; then
        print_fail "$cmd: $count competing providers:$counted (first on PATH: $first_on_path)"
    else
        print_fail "$cmd is installed $count times:$counted"
    fi
    return 1
}

# Print the owner of one PATH entry for a command: "mise" or the real file.
# Return 1 for a transparent dispatcher or unreadable path, 2 for an
# unresolved Omarchy mise shim (not proof of a separate install).
mise_command_owner() {
    local cmd="$1" path="$2" real selected
    mise_is_agent_dispatcher "$cmd" "$path" && return 1
    real="$(mise_real_path "$path")" || return 1
    if [ "$path" != "$real" ] && mise_is_agent_dispatcher "$cmd" "$real"; then return 1; fi
    case "$path:$real" in
        */mise/shims/*:* | *:*/bin/mise)
            # A shim runs what mise selects, which may live outside mise.
            # MISE_AUTO_INSTALL=0: a check never installs anything.
            real=mise
            if selected="$(MISE_AUTO_INSTALL=0 mise_in_host_context mise which "$cmd" 2>/dev/null)" &&
                [ -f "$selected" ] && [ -x "$selected" ]; then
                real="$(mise_real_path "$selected")" || real=mise
                mise_is_agent_dispatcher "$cmd" "$real" && return 1
            elif on_os linux; then
                return 2
            fi
            ;;
    esac
    case "$real" in */mise/shims/* | */bin/mise | */mise/installs/*) real=mise ;; esac
    printf '%s' "$real"
}

# The file behind a path, with every symlink followed.
mise_real_path() {
    local dir real
    dir="$(cd -P -- "$(dirname "$1")" 2>/dev/null && pwd -P)" || return 1
    real="${dir%/}/${1##*/}"
    while [ -L "$real" ]; do real="$(link_target_of "$real")" || break; done
    printf '%s' "$real"
}

# True when $1 is already in the owner list $2...: same name, or the same file
# (a hard link, like a rustup proxy installed without symlinks).
mise_owner_listed() {
    local owner="$1" listed
    shift
    for listed in "$@"; do
        [ "$listed" = "$owner" ] && return 0
        [ "$listed" != mise ] && [ "$owner" != mise ] && [ "$listed" -ef "$owner" ] && return 0
    done
    return 1
}

# True when $2 is exactly the dispatcher omarchy-agent-account-dispatch writes
# for $1. Any other wrapper is counted like an install.
mise_is_agent_dispatcher() {
    local cmd="$1" path="$2"
    on_os linux || return 1
    case "$cmd:$path" in
        claude:*/omarchy/agent-accounts/bin/claude | codex:*/omarchy/agent-accounts/bin/codex) ;;
        *) return 1 ;;
    esac
    [ -f "$path" ] || return 1
    [ "$(cat "$path")" = "#!/bin/bash
exec omarchy-agent-account-exec $cmd \"\$@\"" ]
}

# Print the packages that hard-depend on the system package owning file $1;
# returns 1 when none do, or the file isn't from pacman (macOS, mise, by hand).
mise_system_dependents() {
    local package required
    command_exists pacman || return 1
    package="$(LC_ALL=C pacman -Qqo "$1" 2>/dev/null)" && [ -n "$package" ] || return 1
    required="$(LC_ALL=C pacman -Qi "$package" 2>/dev/null | sed -n 's/^Required By *: *//p')" || return 1
    case "$required" in "" | None) return 1 ;; esac
    # shellcheck disable=SC2086 # squeeze pacman's column spacing
    set -- $required
    printf '%s is required by%s' "$package" "$(printf ' %s' "$@")"
}
