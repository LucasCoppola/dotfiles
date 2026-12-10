# Linking: home/ mirrors $HOME, except home/linux/ and home/macos/, which mirror
# $HOME too but are linked only on that OS. Links are relative symlinks.
#
# A "unit" is what gets one symlink: a top-level entry of a package, or an
# entry inside a container directory. Containers (~/.config, ~/.local/bin, ...)
# are always real directories that many apps write into, so they are created
# before linking and never become symlinks themselves. Every other directory
# is linked whole, so files that apps or agents create inside it land in the repo.
#
# Recovery: dot never stops over something it can fix without losing data.
# Whatever it replaces is either in git, identical to the repo or the OS
# default, or moved to the leftovers folder (link_set_aside) for you to review.
# shellcheck shell=bash

DOT_CONTAINER_DIRS=".config .local .local/bin .local/share .local/state"

# Where a machine's default config comes from, as "<dir>" or "<dir>:<prefix>"
# (<dir>/x is the default for $HOME/<prefix>/x). Units identical to these
# defaults are replaced: nothing in them is lost.
DOT_DEFAULT_CONFIG_DIRS="${DOT_DEFAULT_CONFIG_DIRS:-/etc/skel /usr/share/omarchy/config:.config /usr/share/omarchy/default:.config}"

# Folders inside home/ that hold one OS's files instead of mirroring $HOME.
DOT_OS_DIRS="linux macos"

# Package directories for this OS, relative to the repo.
link_packages() {
    local pkg
    for pkg in home "home/$DOT_OS"; do
        [ -d "$DOT_REPO/$pkg" ] && printf '%s\n' "$pkg"
    done
}

is_os_dir() {
    case " $DOT_OS_DIRS " in *" $1 "*) return 0 ;; esac
    return 1
}

is_container_dir() {
    local dir
    for dir in $DOT_CONTAINER_DIRS; do
        [ "$1" = "$dir" ] && return 0
    done
    return 1
}

# Repo bookkeeping inside a package; never linked.
is_link_skipped_name() {
    case "$1" in .git | .gitignore | .gitmodules) return 0 ;; esac
    return 1
}

# Print "<package> <relative path>" for every unit, recursing into containers.
link_units() {
    local pkg
    while read -r pkg; do
        link_units_in "$pkg" ""
    done < <(link_packages)
}

link_units_in() {
    local pkg="$1" rel="$2" entry name unit
    while IFS= read -r entry; do
        name="${entry##*/}"
        is_link_skipped_name "$name" && continue
        [ "$pkg" = home ] && [ -z "$rel" ] && is_os_dir "$name" && continue
        unit="${rel:+$rel/}$name"
        if [ -d "$entry" ] && [ ! -L "$entry" ] && is_container_dir "$unit"; then
            link_units_in "$pkg" "$unit"
        else
            printf '%s %s\n' "$pkg" "$unit"
        fi
    done < <(find "$DOT_REPO/$pkg${rel:+/$rel}" -mindepth 1 -maxdepth 1 | LC_ALL=C sort)
}

# Two packages providing the same unit: only one can be linked.
link_duplicate_units() {
    link_units | cut -d' ' -f2- | LC_ALL=C sort | uniq -d
}

# Packages that provide <unit>, one per line.
link_unit_packages() {
    local pkg
    while read -r pkg; do
        if [ -e "$DOT_REPO/$pkg/$1" ] || [ -L "$DOT_REPO/$pkg/$1" ]; then
            printf '%s\n' "$pkg"
        fi
    done < <(link_packages)
}

# True when git tracks anything at or below <repo path>. Paths are literal, so
# a unit named with * or [ ] doesn't match others.
link_path_is_tracked() {
    [ -n "$(GIT_LITERAL_PATHSPECS=1 git -C "$DOT_REPO" ls-files -- "$1" 2>/dev/null)" ]
}

# True when a commit deleted files at or below <repo path>: the mark a move or
# removal leaves. A copy you just created has no such history.
link_path_was_deleted() {
    [ -n "$(GIT_LITERAL_PATHSPECS=1 git -C "$DOT_REPO" log -1 --format=%h --diff-filter=D -- "$1" 2>/dev/null)" ]
}

# --- Units to leave alone for the rest of this run ---------------------------
# Lines of "<pkg> <unit>"; "* <unit>" skips the unit in every package.

LINK_SKIPPED=""

link_skip() { LINK_SKIPPED="$LINK_SKIPPED$1 $2"$'\n'; }

link_is_skipped() {
    case $'\n'"$LINK_SKIPPED" in *$'\n'"$1 $2"$'\n'* | *$'\n'"* $2"$'\n'*) return 0 ;; esac
    return 1
}

# --- Setting things aside instead of deleting them ---------------------------

LINK_ASIDE_STAMP=""
LINK_ASIDE_NOTED=0

link_leftover_root() {
    printf '%s/dot/leftovers' "${XDG_STATE_HOME:-$HOME/.local/state}"
}

# Pick this run's leftovers folder. Call once, before anything runs in a
# subshell, so every set-aside file of a run lands in the same place.
link_aside_begin() {
    local stamp n=1
    stamp="$(date +%Y%m%d-%H%M%S)"
    LINK_ASIDE_STAMP="$stamp"
    while [ -e "$(link_leftover_root)/$LINK_ASIDE_STAMP" ]; do
        n=$((n + 1))
        LINK_ASIDE_STAMP="$stamp-$n"
    done
    LINK_ASIDE_NOTED=0
}

link_aside_dir() {
    [ -n "$LINK_ASIDE_STAMP" ] || link_aside_begin
    printf '%s/%s' "$(link_leftover_root)" "$LINK_ASIDE_STAMP"
}

# Put "review the leftovers" on the checklist, once per run.
link_note_aside() {
    [ "$LINK_ASIDE_NOTED" = 1 ] && return 0
    LINK_ASIDE_NOTED=1
    add_todo "review what dot set aside in $(display_path "$(link_aside_dir)"), keep what you need, then delete it"
}

# Move <path> into this run's leftovers folder as <name>: "home/<unit>" for
# something from $HOME, "repo/<pkg>/<unit>" for something from the repo.
link_set_aside() {
    local path="$1" dest
    dest="$(link_aside_dir)/$2"
    if [ "$DOT_DRY_RUN" = 1 ]; then
        print_info "would move $(display_path "$path") to $(display_path "$dest")"
        return 0
    fi
    if ! { mkdir -p "$(dirname "$dest")" && mv "$path" "$dest"; }; then
        print_fail "could not move $(display_path "$path") to $(display_path "$dest")"
        return 1
    fi
    print_warn "moved $(display_path "$path") to $(display_path "$dest")"
    link_note_aside
}

# --- Folders that moved between packages -------------------------------------

# A unit moved between packages (say home/linux/ to home/) leaves behind the
# ignored and untracked files that apps wrote through the old link. Print the
# package that owns <unit> when exactly one of its copies is tracked by git and
# git deleted files from every other copy: those are such leftovers. Fails when
# that can't be told apart, such as a new copy you haven't committed yet.
link_duplicate_owner() {
    local pkg owner="" count=0
    while read -r pkg; do
        if link_path_is_tracked "$pkg/$1"; then
            owner="$pkg"
            count=$((count + 1))
        elif ! link_path_was_deleted "$pkg/$1"; then
            return 1
        fi
    done < <(link_unit_packages "$1")
    [ "$count" = 1 ] || return 1
    printf '%s' "$owner"
}

# Every duplicate unit as "<owner> <unit>" when it is a move leftover
# (link_duplicate_owner), or "- <unit>" when it can't be told apart.
link_duplicates() {
    local unit owner
    while IFS= read -r unit; do
        [ -n "$unit" ] || continue
        owner="$(link_duplicate_owner "$unit")" || owner=-
        printf '%s %s\n' "$owner" "$unit"
    done <<<"$(link_duplicate_units)"
}

# The packages besides <owner> that provide <unit>: its leftover copies.
link_leftover_packages() {
    local pkg
    while read -r pkg; do
        [ "$pkg" = "$1" ] || printf '%s\n' "$pkg"
    done < <(link_unit_packages "$2")
}

# True when two paths hold the same file, or are symlinks to the same place.
link_same_file() {
    if [ -L "$1" ] || [ -L "$2" ]; then
        [ -L "$1" ] && [ -L "$2" ] && [ "$(readlink "$1")" = "$(readlink "$2")" ]
    else
        [ -f "$1" ] && [ -f "$2" ] && cmp -s "$1" "$2"
    fi
}

# Merge an untracked leftover <from> into the owner copy <to>: files missing
# there are moved in, identical ones dropped, and differing ones set aside under
# <aside>, so the tracked copy always wins. Prints how many were set aside.
link_merge_leftover() {
    local from="$1" to="$2" aside="$3" entry rel dest kept=0
    if [ ! -d "$from" ] || [ -L "$from" ] || [ ! -d "$to" ] || [ -L "$to" ]; then
        if link_same_file "$from" "$to"; then
            rm -f "$from" || return 1
            printf '0'
            return 0
        fi
        # A file, or a file on one side and a folder on the other: set it aside whole.
        { mkdir -p "$(dirname "$aside")" && mv "$from" "$aside"; } || return 1
        printf '1'
        return 0
    fi
    while IFS= read -r entry; do
        rel="${entry#"$from"/}"
        dest="$to/$rel"
        if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
            { mkdir -p "$(dirname "$dest")" && mv "$entry" "$dest"; } || return 1
        elif link_same_file "$entry" "$dest"; then
            rm -f "$entry" || return 1
        else
            { mkdir -p "$(dirname "$aside/$rel")" && mv "$entry" "$aside/$rel"; } || return 1
            kept=$((kept + 1))
        fi
    done < <(find "$from" -mindepth 1 ! -type d)
    find "$from" -depth -type d -empty -delete 2>/dev/null
    [ ! -e "$from" ] || return 1
    printf '%s' "$kept"
}

# Fold leftover copies of moved units into the tracked copy. A duplicate that
# can't be told apart is skipped (the rest still gets linked) and goes on the
# checklist. Returns 1 when any duplicate is left.
link_recover_duplicates() {
    local unit owner pkg kept left=""
    while read -r owner unit; do
        if [ "$owner" = - ]; then
            left="${left:+$left, }$unit"
            link_skip '*' "$unit"
            continue
        fi
        while read -r pkg; do
            if [ "$DOT_DRY_RUN" = 1 ]; then
                print_info "would merge leftover $pkg/$unit into $owner/$unit"
                link_skip "$pkg" "$unit"
                continue
            fi
            if ! kept="$(link_merge_leftover "$DOT_REPO/$pkg/$unit" "$DOT_REPO/$owner/$unit" \
                "$(link_aside_dir)/repo/$pkg/$unit")"; then
                print_fail "could not merge leftover $pkg/$unit into $owner/$unit"
                left="${left:+$left, }$unit"
                link_skip '*' "$unit"
                continue
            fi
            print_info "merged leftover $pkg/$unit into $owner/$unit (it moved in git)"
            if [ "$kept" -gt 0 ]; then
                print_warn "$kept leftover file(s) differ from $owner/$unit; set aside in $(display_path "$(link_aside_dir)/repo/$pkg/$unit")"
                link_note_aside
            fi
        done < <(link_leftover_packages "$owner" "$unit")
    done < <(link_duplicates)
    [ -z "$left" ] && return 0
    print_fail "the same path is in more than one package, so it is not linked: $left"
    add_todo "keep one copy of $left in the repo, delete the others, then run \`dot update\`"
    return 1
}

# --- Folders removed from git --------------------------------------------------

# True when git once tracked <pkg>/<unit>, tracks nothing there now, and the
# folder survives anyway: what an app wrote through the link after its config
# was removed from the repo. Linking it again would bring the config back.
link_unit_is_orphan() {
    ! link_path_is_tracked "$1/$2" && link_path_was_deleted "$1/$2"
}

# Set aside every orphan unit, so its link is dropped instead of renewed.
link_recover_orphans() {
    local pkg unit status=0
    while read -r pkg unit; do
        link_is_skipped "$pkg" "$unit" && continue
        link_unit_is_orphan "$pkg" "$unit" || continue
        print_info "$pkg/$unit was removed from git; setting aside what was left in it"
        link_skip "$pkg" "$unit"
        link_set_aside "$DOT_REPO/$pkg/$unit" "repo/$pkg/$unit" || status=1
    done < <(link_units)
    return "$status"
}

# --- Links whose source is gone ------------------------------------------------

# The absolute path a symlink points to, normalized, whether or not it exists.
link_raw_target() (
    local link="$1" target dir out="" part
    target="$(readlink "$link")" || return 1
    case "$target" in
        /*) ;;
        *) dir="$(cd -P "$(dirname "$link")" && pwd -P)" || return 1
           target="$dir/$target" ;;
    esac
    set -f
    IFS=/
    for part in $target; do
        case "$part" in
            '' | .) ;;
            ..) out="${out%/*}" ;;
            *) out="$out/$part" ;;
        esac
    done
    printf '%s' "${out:-/}"
)

# Symlinks in $HOME or a container that point into the repo at something that
# no longer exists: units removed or moved upstream, or links from an older
# repo layout. Prints their paths.
link_stale_links() {
    local dir entry target
    for dir in "" $DOT_CONTAINER_DIRS; do
        [ -d "$HOME${dir:+/$dir}" ] || continue
        while IFS= read -r entry; do
            [ -e "$entry" ] && continue
            target="$(link_raw_target "$entry")" || continue
            case "$target" in "$DOT_REPO"/*) printf '%s\n' "$entry" ;; esac
        done < <(find "$HOME${dir:+/$dir}" -mindepth 1 -maxdepth 1 -type l)
    done
}

link_prune_stale_links() {
    local entry
    while IFS= read -r entry; do
        [ -n "$entry" ] || continue
        print_info "removing $(display_path "$entry") (it pointed at something no longer in the repo)"
        run_or_print rm -f "$entry"
    done <<<"$(link_stale_links)"
}

# --- Linking -------------------------------------------------------------------

# The path a symlink points to, with its parent directories resolved.
link_target_of() {
    local link="$1" target dir
    target="$(readlink "$link")"
    case "$target" in /*) ;; *) target="$(dirname "$link")/$target" ;; esac
    dir="$(cd -P "$(dirname "$target")" 2>/dev/null && pwd -P)" || return 1
    printf '%s/%s' "$dir" "${target##*/}"
}

# True when every non-directory below $1 is a symlink into the repo.
# This is a unit linked file by file (an older tool, or a folder that already existed).
link_dir_holds_only_repo_links() {
    local entry target
    while IFS= read -r entry; do
        [ -L "$entry" ] || return 1
        target="$(link_target_of "$entry")" || return 1
        case "$target" in "$DOT_REPO"/*) ;; *) return 1 ;; esac
    done < <(find "$1" -mindepth 1 ! -type d)
    return 0
}

# True when $HOME/<unit> is an untouched default: it, or every file in it, is identical
# to the same file in one of DOT_DEFAULT_CONFIG_DIRS (Omarchy config, /etc/skel).
link_is_default_config() {
    local unit="$1" spec dir prefix rest
    for spec in $DOT_DEFAULT_CONFIG_DIRS; do
        dir="${spec%%:*}"
        prefix=""
        [ "$spec" != "$dir" ] && prefix="${spec#*:}"
        if [ -n "$prefix" ]; then
            case "$unit" in "$prefix"/*) rest="${unit#"$prefix"/}" ;; *) continue ;; esac
        else
            rest="$unit"
        fi
        if [ -d "$HOME/$unit" ]; then
            [ -d "$dir/$rest" ] && link_dir_matches "$HOME/$unit" "$dir/$rest" && return 0
        else
            [ -f "$dir/$rest" ] && cmp -s "$HOME/$unit" "$dir/$rest" && return 0
        fi
    done
    return 1
}

# True when every non-directory below $1 also exists below $2 with the same
# content (symlinks: pointing at the same place).
link_dir_matches() {
    local actual="$1" expected="$2" entry
    while IFS= read -r entry; do
        link_same_file "$entry" "$expected/${entry#"$actual"/}" || return 1
    done < <(find "$actual" -mindepth 1 ! -type d)
    return 0
}

# Classify $HOME/<unit> against the repo source:
#   linked   correct relative symlink, nothing to do
#   absent   nothing there yet
#   relink   a symlink, but wrong, broken or absolute (old dot layout): safe to remove
#   copy     a file or directory whose content is all in the repo: safe to remove
#   unfolded a directory holding only links into the repo: safe to fold
#   default  the machine's default config (Omarchy, /etc/skel): safe to remove
#   file     a file that differs from the repo: set aside
#   data     a directory with content dot does not know: set aside
link_state() {
    local unit="$1" source="$2" target="$HOME/$1"
    if [ -L "$target" ]; then
        case "$(readlink "$target")" in
            /*) printf 'relink' ;;
            *) [ "$(link_target_of "$target")" = "$source" ] && printf 'linked' || printf 'relink' ;;
        esac
    elif [ ! -e "$target" ]; then
        printf 'absent'
    elif [ ! -d "$target" ]; then
        if [ -f "$source" ] && cmp -s "$target" "$source"; then
            printf 'copy'
        elif link_is_default_config "$unit"; then
            printf 'default'
        else
            printf 'file'
        fi
    elif [ -d "$source" ] && [ ! -L "$source" ] && link_dir_holds_only_repo_links "$target"; then
        printf 'unfolded'
    elif [ -d "$source" ] && link_dir_matches "$target" "$source"; then
        printf 'copy'
    elif link_is_default_config "$unit"; then
        printf 'default'
    else
        printf 'data'
    fi
}

# Make $HOME/<unit> free for its link. Returns 1 when it couldn't be.
link_clear_target() {
    local unit="$1" state="$2" target="$HOME/$1"
    case "$state" in
        linked | absent) return 0 ;;
        relink)
            print_info "replacing $(display_path "$target") (a link to somewhere else)"
            run_or_print rm -f "$target"
            ;;
        copy)
            print_info "replacing $(display_path "$target") (a copy of the repo version)"
            run_or_print rm -rf "$target"
            ;;
        unfolded)
            print_info "folding $(display_path "$target") into one link"
            run_or_print rm -rf "$target"
            ;;
        default)
            print_info "replacing default config $(display_path "$target")"
            run_or_print rm -rf "$target"
            ;;
        file | data)
            print_info "$(display_path "$target") has changes that are not in the repo; setting it aside"
            link_set_aside "$target" "home/$unit"
            ;;
    esac
}

# Recover what can be recovered, then link every unit. Returns 1 when linking
# can't start (a container that isn't a real directory), 2 when some units are
# left unlinked: later components still run, and the summary reports it.
link_apply() {
    local pkg unit source state dir status=0
    for dir in $DOT_CONTAINER_DIRS; do
        if [ -L "$HOME/$dir" ] || { [ -e "$HOME/$dir" ] && [ ! -d "$HOME/$dir" ]; }; then
            print_fail "$(display_path "$HOME/$dir") must be a real directory"
            return 1
        fi
        [ -d "$HOME/$dir" ] || run_or_print mkdir -p "$HOME/$dir"
    done

    LINK_SKIPPED=""
    link_aside_begin
    link_recover_duplicates || status=2
    link_recover_orphans || status=2

    while read -r pkg unit; do
        link_is_skipped "$pkg" "$unit" && continue
        source="$DOT_REPO/$pkg/$unit"
        state="$(link_state "$unit" "$source")"
        [ "$state" = linked ] && continue
        if link_clear_target "$unit" "$state"; then
            link_create "$unit" "$source" || status=2
        else
            status=2
        fi
    done < <(link_units)

    link_prune_stale_links
    [ "$status" = 0 ] && [ "$DOT_DRY_RUN" = 0 ] && print_ok "dotfiles linked"
    return "$status"
}

# Link $HOME/<unit> to <source> with a relative path, so the link survives
# $HOME being mounted or synced elsewhere.
link_create() {
    local unit="$1" source="$2" from
    if [ "$DOT_DRY_RUN" = 1 ]; then
        print_info "would link $(display_path "$HOME/$unit")"
        return 0
    fi
    from="$(cd -P "$(dirname "$HOME/$unit")" && pwd -P)" || return 1
    ln -s "$(link_relative_path "$from" "$source")" "$HOME/$unit" ||
        { print_fail "could not link $(display_path "$HOME/$unit")"; return 1; }
}

# The path to $2 relative to directory $1. Both absolute, with symlinks resolved.
link_relative_path() {
    local from="$1" to="$2" up=""
    while [ -n "$from" ]; do
        case "$to/" in "$from"/*) break ;; esac
        from="${from%/*}"
        up="../$up"
    done
    printf '%s%s' "$up" "${to#"$from"/}"
}

# Doctor: report every unit that is not a correct link, and what `dot update`
# would recover. Only what update can't fix by itself fails.
link_check() {
    local pkg unit state problems=0 linked=0 owner entry
    LINK_SKIPPED=""
    while read -r owner unit; do
        if [ "$owner" = - ]; then
            print_fail "the same path is in more than one package: $unit"
            link_skip '*' "$unit"
            problems=1
            continue
        fi
        print_warn "$unit has a leftover copy outside $owner/ (it moved in git); \`dot update\` merges it"
        while read -r pkg; do link_skip "$pkg" "$unit"; done < <(link_leftover_packages "$owner" "$unit")
    done < <(link_duplicates)
    while read -r pkg unit; do
        link_is_skipped "$pkg" "$unit" && continue
        if link_unit_is_orphan "$pkg" "$unit"; then
            print_warn "$pkg/$unit was removed from git but is still in the repo folder; \`dot update\` sets it aside"
            continue
        fi
        state="$(link_state "$unit" "$DOT_REPO/$pkg/$unit")"
        case "$state" in
            linked) linked=$((linked + 1)) ;;
            absent) print_fail "$(display_path "$HOME/$unit") is not linked; run \`dot update\`"; problems=1 ;;
            relink) print_fail "$(display_path "$HOME/$unit") links somewhere else; run \`dot update\`"; problems=1 ;;
            copy | default) print_fail "$(display_path "$HOME/$unit") is not a link, but holds nothing new; run \`dot update\`"; problems=1 ;;
            unfolded) print_warn "$(display_path "$HOME/$unit") is linked file by file, so new files there stay out of the repo; run \`dot update\`" ;;
            file | data) print_fail "$(display_path "$HOME/$unit") is not a link and has changes that are not in the repo; \`dot update\` sets it aside"; problems=1 ;;
        esac
    done < <(link_units)
    while IFS= read -r entry; do
        [ -n "$entry" ] || continue
        print_warn "$(display_path "$entry") points at something no longer in the repo; \`dot update\` removes it"
    done <<<"$(link_stale_links)"
    [ "$problems" = 0 ] && print_ok "$linked links are correct"
    return "$problems"
}
