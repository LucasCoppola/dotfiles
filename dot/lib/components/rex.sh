# Rex app settings: writes home/macos/.config/rex/macos-defaults.conf with
# `defaults write` (macOS only). init.lua itself is linked like any config.
# shellcheck shell=bash

DOT_REX_DOMAIN=com.superlogical.rex

rex_defaults_file() { printf '%s' "$DOT_REPO/home/macos/.config/rex/macos-defaults.conf"; }

# Print "key<TAB>type<TAB>value" for each setting; the value is the rest of the line.
rex_settings() {
    local key type value
    while read -r key type value; do
        case "$key" in '' | '#'*) continue ;; esac
        printf '%s\t%s\t%s\n' "$key" "$type" "$value"
    done <"$(rex_defaults_file)"
}

# `defaults read` prints bools as 1/0.
rex_expected() {
    case "$1:$2" in
        bool:true) printf 1 ;;
        bool:false) printf 0 ;;
        *) printf '%s' "$2" ;;
    esac
}

rex_apply() {
    on_os macos && [ -f "$(rex_defaults_file)" ] || return 0
    local key type value changed=0 status=0
    while IFS="$(printf '\t')" read -r key type value; do
        [ "$(defaults read "$DOT_REX_DOMAIN" "$key" 2>/dev/null)" = "$(rex_expected "$type" "$value")" ] && continue
        run_or_print defaults write "$DOT_REX_DOMAIN" "$key" "-$type" "$value" || status=1
        changed=$((changed + 1))
    done < <(rex_settings)
    if [ "$changed" -eq 0 ]; then
        print_ok "rex settings are up to date"
    else
        print_ok "rex settings: $changed written (relaunch Rex to apply)"
    fi
    return "$status"
}

component_rex_install() { rex_apply; }
component_rex_update() { rex_apply; }

component_rex_check() {
    on_os macos && [ -f "$(rex_defaults_file)" ] || return 0
    local key type value actual drift=0
    while IFS="$(printf '\t')" read -r key type value; do
        actual="$(defaults read "$DOT_REX_DOMAIN" "$key" 2>/dev/null)"
        [ "$actual" = "$(rex_expected "$type" "$value")" ] && continue
        print_warn "rex: $key is '${actual:-unset}', repo has '$value'"
        drift=1
    done < <(rex_settings)
    [ "$drift" -eq 0 ] && print_ok "rex settings match the repo"
    # ponytail: drift is a warning, not a failure; changing a setting in the app is normal.
    return 0
}
