# macOS settings: writes every home/macos/.config/macos-defaults/<domain>.conf
# with `defaults write` (macOS only). The file name is the defaults domain
# (NSGlobalDomain is the global one), so adding an app or system pane is a new
# file, not code.
#
# Line format: KEY TYPE VALUE, the value being the rest of the line. TYPE is string,
# int, float, bool, or plist: a raw plist fragment (<data>…</data>, <array>…</array>)
# for values the other types can't express.
# shellcheck shell=bash

macos_defaults_files() {
    local file
    for file in "$DOT_REPO"/home/macos/.config/macos-defaults/*.conf; do
        [ -f "$file" ] && printf '%s\n' "$file"
    done
}

macos_defaults_domain() { basename "$1" .conf; }

# Print "key<TAB>type<TAB>value" for each setting in a conf file.
macos_defaults_settings() {
    local key type value
    while read -r key type value; do
        case "$key" in '' | '#'*) continue ;; esac
        printf '%s\t%s\t%s\n' "$key" "$type" "$value"
    done <"$1"
}

# The value as the domain holds it, comparable with macos_defaults_expected.
# `defaults read` truncates data, so plist values are compared as XML via plutil.
# ponytail: plutil key paths split on dots, so plist-type keys can't contain one.
macos_defaults_actual() {
    local domain="$1" key="$2" type="$3"
    if [ "$type" = plist ]; then
        defaults export "$domain" - 2>/dev/null | plutil -extract "$key" xml1 -o - - 2>/dev/null
    else
        defaults read "$domain" "$key" 2>/dev/null
    fi
}

# `defaults read` prints bools as 1/0.
macos_defaults_expected() {
    local type="$1" value="$2"
    case "$type:$value" in
        bool:true) printf 1 ;;
        bool:false) printf 0 ;;
        plist:*) printf '<plist version="1.0"><dict><key>v</key>%s</dict></plist>' "$value" |
            plutil -extract v xml1 -o - - ;;
        *) printf '%s' "$value" ;;
    esac
}

macos_defaults_write() {
    local domain="$1" key="$2" type="$3" value="$4"
    if [ "$type" = plist ]; then
        run_or_print defaults write "$domain" "$key" "$value"
    else
        run_or_print defaults write "$domain" "$key" "-$type" "$value"
    fi
}

macos_defaults_apply() {
    on_os macos || return 0
    local file domain key type value changed total=0 status=0 logout=0
    while read -r file; do
        domain="$(macos_defaults_domain "$file")"
        changed=0
        while IFS="$(printf '\t')" read -r key type value; do
            [ "$(macos_defaults_actual "$domain" "$key" "$type")" = "$(macos_defaults_expected "$type" "$value")" ] && continue
            macos_defaults_write "$domain" "$key" "$type" "$value" || status=1
            changed=$((changed + 1))
        done < <(macos_defaults_settings "$file")
        [ "$changed" -eq 0 ] && continue
        total=$((total + changed))
        print_ok "$domain: $changed written"
        case "$domain" in
            NSGlobalDomain | com.apple.*) logout=1 ;;
            *) add_todo "Relaunch the app for $domain (if a setting reverts, quit it and run dot update)" ;;
        esac
    done < <(macos_defaults_files)
    [ "$logout" -eq 1 ] && add_todo "Log out and back in to apply the macOS settings"
    [ "$total" -eq 0 ] && print_ok "macOS settings are up to date"
    return "$status"
}

component_macos_defaults_install() { macos_defaults_apply; }
component_macos_defaults_update() { macos_defaults_apply; }

component_macos_defaults_check() {
    on_os macos || return 0
    local file domain key type value actual drift=0
    while read -r file; do
        domain="$(macos_defaults_domain "$file")"
        while IFS="$(printf '\t')" read -r key type value; do
            actual="$(macos_defaults_actual "$domain" "$key" "$type")"
            [ "$actual" = "$(macos_defaults_expected "$type" "$value")" ] && continue
            if [ "$type" = plist ]; then
                print_warn "$domain: $key differs from the repo"
            else
                print_warn "$domain: $key is '${actual:-unset}', repo has '$value'"
            fi
            drift=1
        done < <(macos_defaults_settings "$file")
    done < <(macos_defaults_files)
    [ "$drift" -eq 0 ] && print_ok "macOS settings match the repo"
    # ponytail: drift is a warning, not a failure; changing a setting in the app is normal.
    return 0
}
