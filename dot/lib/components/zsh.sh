# zsh: login shell, oh-my-zsh and the two plugins it does not update itself.
# oh-my-zsh updates itself (`zstyle ':omz:update' mode auto` in .zshrc).
# shellcheck shell=bash

DOT_ZSH_PLUGINS="zsh-users/zsh-autosuggestions zsh-users/zsh-syntax-highlighting"

# Same path as ZSH in home/.zshrc; not $ZSH, which belongs to the calling shell.
zsh_omz_dir() { printf '%s' "$HOME/.oh-my-zsh"; }

zsh_login_shell() {
    if on_os macos; then
        dscl . -read "/Users/$USER" UserShell 2>/dev/null | awk '{print $2}'
    else
        getent passwd "$USER" | cut -d: -f7
    fi
}

component_zsh_install() {
    local omz plugin dir zsh_path status=0
    omz="$(zsh_omz_dir)"
    if [ -d "$omz" ]; then
        print_ok "oh-my-zsh is installed"
    else
        run_or_print git clone --quiet --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$omz" || return 1
    fi
    for plugin in $DOT_ZSH_PLUGINS; do
        dir="$omz/custom/plugins/${plugin#*/}"
        [ -d "$dir/.git" ] && continue
        zsh_clone_plugin "$plugin" "$dir" || status=1
    done

    zsh_path="$(command -v zsh)" || { print_fail "zsh is not installed"; return 1; }
    case "$(zsh_login_shell)" in
        */zsh) print_ok "zsh is the login shell" ;;
        *)
            if [ -t 0 ] && run_or_print chsh -s "$zsh_path"; then
                print_ok "login shell changed to zsh (takes effect at next login)"
            else
                add_todo "make zsh your login shell: chsh -s $zsh_path"
            fi
            ;;
    esac
    return "$status"
}

# Clone a plugin into <dir>, replacing whatever is there: dot owns these
# folders, and a folder that isn't a git clone (an interrupted clone, a copy)
# would never update.
zsh_clone_plugin() {
    local plugin="$1" dir="$2"
    if [ -e "$dir" ]; then
        print_info "${plugin#*/} is not a git clone; cloning it again"
        run_or_print rm -rf "$dir" || return 1
    fi
    run_or_print git clone --quiet --depth 1 "https://github.com/$plugin.git" "$dir"
}

# Bring a plugin clone to its upstream. A fast-forward fails after upstream
# rewrites history or when the shallow clone diverged; dot owns the clone, so
# reset it rather than fail on every update.
zsh_update_plugin() {
    local dir="$1"
    run_or_print git -C "$dir" pull --quiet --ff-only 2>/dev/null && return 0
    print_info "${dir##*/} can't fast-forward; resetting it to upstream"
    run_or_print git -C "$dir" fetch --quiet --depth 1 origin &&
        run_or_print git -C "$dir" reset --quiet --hard '@{upstream}'
}

component_zsh_update() {
    local plugin dir status=0
    for plugin in $DOT_ZSH_PLUGINS; do
        dir="$(zsh_omz_dir)/custom/plugins/${plugin#*/}"
        if [ ! -d "$dir/.git" ]; then
            [ -d "$(zsh_omz_dir)" ] || continue
            zsh_clone_plugin "$plugin" "$dir" || { print_warn "could not install ${plugin#*/}"; status=1; }
            continue
        fi
        zsh_update_plugin "$dir" || { print_warn "could not update ${plugin#*/}"; status=1; }
    done
    [ "$status" = 0 ] && print_ok "zsh plugins updated"
    return "$status"
}

component_zsh_check() {
    local problems=0 plugin
    case "$(zsh_login_shell)" in
        */zsh) print_ok "zsh is the login shell" ;;
        *) print_fail "login shell is $(zsh_login_shell), not zsh"; problems=1 ;;
    esac
    if [ -d "$(zsh_omz_dir)" ]; then
        print_ok "oh-my-zsh is installed"
    else
        print_fail "oh-my-zsh is missing"
        problems=1
    fi
    for plugin in $DOT_ZSH_PLUGINS; do
        [ -d "$(zsh_omz_dir)/custom/plugins/${plugin#*/}/.git" ] && continue
        print_fail "zsh plugin ${plugin#*/} is missing; run \`dot update\`"
        problems=1
    done
    return "$problems"
}
