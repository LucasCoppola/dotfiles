#!/usr/bin/env bats
# Linking: what gets linked, what gets replaced, and what is protected.

load test-helpers

setup() {
    dot_test_setup
    repo_file home/.zshrc
    repo_file home/.agents/skills/a/SKILL.md
    repo_file home/.config/nvim/init.lua
    repo_file home/.local/bin/tool
    repo_file home/linux/.config/hypr/hyprland.lua
    repo_file home/macos/.config/aerospace/aerospace.toml
}

teardown() { dot_test_teardown; }

@test "fresh home: links folders whole and keeps containers real" {
    run dot init --only links
    [ "$status" -eq 0 ]
    assert_linked .zshrc home/.zshrc
    assert_linked .agents home/.agents
    assert_linked .config/nvim home/.config/nvim
    assert_linked .local/bin/tool home/.local/bin/tool
    [ -d "$HOME/.config" ] && [ ! -L "$HOME/.config" ]
    [ -d "$HOME/.local/bin" ] && [ ! -L "$HOME/.local/bin" ]
}

@test "only this OS's package is linked" {
    run dot init --only links
    assert_linked .config/hypr home/linux/.config/hypr
    [ ! -e "$HOME/.config/aerospace" ]
}

@test "the OS folders are never linked as ~/linux or ~/macos" {
    run dot init --only links
    [ "$status" -eq 0 ]
    [ ! -e "$HOME/linux" ] && [ ! -L "$HOME/linux" ]
    [ ! -e "$HOME/macos" ] && [ ! -L "$HOME/macos" ]
    run dot doctor --only links
    [ "$status" -eq 0 ]
}

# The newest run's leftovers folder.
aside_dir() {
    find "$HOME/.local/state/dot/leftovers" -mindepth 1 -maxdepth 1 | LC_ALL=C sort | tail -1
}

@test "a file created inside a linked folder lands in the repo" {
    dot init --only links
    mkdir -p "$HOME/.agents/skills/new"
    echo x >"$HOME/.agents/skills/new/SKILL.md"
    [ -f "$DOT_REPO/home/.agents/skills/new/SKILL.md" ]
}

@test "a copy of the repo file is replaced without setting it aside" {
    cp "$DOT_REPO/home/.zshrc" "$HOME/.zshrc"
    run dot init --only links
    [ "$status" -eq 0 ]
    assert_linked .zshrc home/.zshrc
    [ ! -e "$HOME/.local/state/dot/leftovers" ]
}

@test "a file that differs from the repo is set aside, then linked" {
    echo machine >"$HOME/.zshrc"
    run dot update --only links
    [ "$status" -eq 0 ]
    assert_linked .zshrc home/.zshrc
    [ "$(cat "$(aside_dir)/home/.zshrc")" = machine ]
    [[ "$output" == *"review what dot set aside"* ]]
}

@test "a folder with unknown data is set aside, never deleted, then linked" {
    mkdir -p "$HOME/.config/nvim"
    echo mine >"$HOME/.config/nvim/notes.txt"
    run dot doctor --only links
    [ "$status" -eq 1 ]
    [[ "$output" == *"sets it aside"* ]]
    run dot init --only links
    [ "$status" -eq 0 ]
    assert_linked .config/nvim home/.config/nvim
    [ "$(cat "$(aside_dir)/home/.config/nvim/notes.txt")" = mine ]
    [ ! -e "$DOT_REPO/home/.config/nvim/notes.txt" ]
    run dot doctor --only links
    [ "$status" -eq 0 ]
}

@test "a symlink in a folder counts as the repo's only when it points at the same place" {
    mkdir -p "$HOME/.config/nvim" "$TEST_ROOT/mine"
    ln -s "$TEST_ROOT/mine" "$HOME/.config/nvim/init.lua"
    run dot update --only links
    [ "$status" -eq 0 ]
    assert_linked .config/nvim home/.config/nvim
    [ -L "$(aside_dir)/home/.config/nvim/init.lua" ]
}

@test "a folder with only the repo's files in it is replaced without setting it aside" {
    mkdir -p "$HOME/.config/nvim"
    cp "$DOT_REPO/home/.config/nvim/init.lua" "$HOME/.config/nvim/"
    run dot update --only links
    [ "$status" -eq 0 ]
    assert_linked .config/nvim home/.config/nvim
    [ ! -e "$HOME/.local/state/dot/leftovers" ]
}

@test "init replaces a folder identical to the machine default" {
    mkdir -p "$TEST_ROOT/defaults/hypr" "$HOME/.config/hypr"
    echo default >"$TEST_ROOT/defaults/hypr/hyprland.conf"
    cp "$TEST_ROOT/defaults/hypr/hyprland.conf" "$HOME/.config/hypr/"
    run dot init --only links
    [ "$status" -eq 0 ]
    assert_linked .config/hypr home/linux/.config/hypr
}

@test "a default folder that was changed is set aside, not deleted" {
    mkdir -p "$TEST_ROOT/defaults/hypr" "$HOME/.config/hypr"
    echo default >"$TEST_ROOT/defaults/hypr/hyprland.conf"
    echo changed >"$HOME/.config/hypr/hyprland.conf"
    run dot init --only links
    [ "$status" -eq 0 ]
    assert_linked .config/hypr home/linux/.config/hypr
    [ "$(cat "$(aside_dir)/home/.config/hypr/hyprland.conf")" = changed ]
}

@test "update replaces a default folder too" {
    mkdir -p "$TEST_ROOT/defaults/hypr" "$HOME/.config/hypr"
    echo default >"$TEST_ROOT/defaults/hypr/hyprland.conf"
    cp "$TEST_ROOT/defaults/hypr/hyprland.conf" "$HOME/.config/hypr/"
    run dot update --only links
    [ "$status" -eq 0 ]
    assert_linked .config/hypr home/linux/.config/hypr
    [ ! -e "$HOME/.local/state/dot/leftovers" ]
}

@test "old absolute links are replaced with relative ones" {
    ln -s "$DOT_REPO/home/.zshrc" "$HOME/.zshrc"
    ln -s /somewhere/old/.agents "$HOME/.agents"
    run dot init --only links
    [ "$status" -eq 0 ]
    assert_linked .zshrc home/.zshrc
    assert_linked .agents home/.agents
}

@test "a folder linked file by file is folded into one link" {
    mkdir -p "$HOME/.config/nvim"
    ln -s "$DOT_REPO/home/.config/nvim/init.lua" "$HOME/.config/nvim/init.lua"
    run dot doctor --only links
    [[ "$output" == *"linked file by file"* ]]
    run dot update --only links
    assert_linked .config/nvim home/.config/nvim
}

@test "the same path in two packages is skipped; the rest is linked and later components run" {
    repo_file home/linux/.zshrc
    run dot init --only links,macos_defaults
    [ "$status" -eq 1 ]
    [[ "$output" == *"more than one package, so it is not linked: .zshrc"* ]]
    [[ "$output" != *"required; stopping"* ]]
    [[ "$output" == *"== macos_defaults"* ]]
    [ ! -e "$HOME/.zshrc" ]
    assert_linked .config/nvim home/.config/nvim
    run dot doctor --only links
    [ "$status" -eq 1 ]
    [[ "$output" == *"more than one package: .zshrc"* ]]
}

@test "a link into the repo whose source is gone is removed" {
    dot init --only links
    ln -s "../../repo/home/.config/gone" "$HOME/.config/gone"
    ln -s "$DOT_REPO/home/old-file" "$HOME/.old-file"
    ln -s "$DOT_REPO/.config/old-layout" "$HOME/.config/old-layout"
    ln -s "$TEST_ROOT/not-the-repo" "$HOME/.config/mine"
    run dot doctor --only links
    [ "$status" -eq 0 ]
    [[ "$output" == *"no longer in the repo"* ]]
    run dot update --only links
    [ "$status" -eq 0 ]
    [ ! -L "$HOME/.config/gone" ]
    [ ! -L "$HOME/.old-file" ]
    [ ! -L "$HOME/.config/old-layout" ]
    [ -L "$HOME/.config/mine" ]
}

@test "a folder removed from git is set aside instead of linked again" {
    repo_file home/linux/.config/app/settings.json
    git -C "$DOT_REPO" init -q -b main
    git -C "$DOT_REPO" add -A
    git -C "$DOT_REPO" -c user.name=t -c user.email=t@t commit -qm init
    dot init --only links
    echo state >"$HOME/.config/app/state.json"
    # As a pull does it: the tracked file goes, what the app wrote stays.
    git -C "$DOT_REPO" rm -q home/linux/.config/app/settings.json
    git -C "$DOT_REPO" -c user.name=t -c user.email=t@t commit -qm "drop app"
    run dot doctor --only links
    [[ "$output" == *"removed from git"* ]]
    run dot update --only links
    [ "$status" -eq 0 ]
    [ ! -e "$DOT_REPO/home/linux/.config/app" ]
    [ ! -L "$HOME/.config/app" ]
    [ "$(cat "$(aside_dir)/repo/home/linux/.config/app/state.json")" = state ]
    run dot doctor --only links
    [ "$status" -eq 0 ]
}

@test "a new folder not committed yet is linked, not treated as removed" {
    git -C "$DOT_REPO" init -q -b main
    git -C "$DOT_REPO" add -A
    git -C "$DOT_REPO" -c user.name=t -c user.email=t@t commit -qm init
    repo_file home/.config/new/config
    run dot update --only links
    [ "$status" -eq 0 ]
    assert_linked .config/new home/.config/new
}

# A folder moved in git from home/linux/ to home/, with app state left behind.
moved_folder_setup() {
    repo_file home/linux/.config/app/settings.json
    git -C "$DOT_REPO" init -q -b main
    git -C "$DOT_REPO" add -A
    git -C "$DOT_REPO" -c user.name=t -c user.email=t@t commit -qm init
    dot init --only links
    echo state >"$HOME/.config/app/state.json"
    # As a pull does it: tracked files move, untracked ones stay behind.
    mkdir -p "$DOT_REPO/home/.config/app"
    git -C "$DOT_REPO" mv home/linux/.config/app/settings.json home/.config/app/settings.json
    git -C "$DOT_REPO" -c user.name=t -c user.email=t@t commit -qm "move app"
}

@test "a folder moved between packages: leftovers are merged and the link follows" {
    moved_folder_setup
    run dot doctor --only links
    [[ "$output" == *"leftover copy"* ]]
    run dot update --only links
    [ "$status" -eq 0 ]
    [ ! -e "$DOT_REPO/home/linux/.config/app" ]
    assert_linked .config/app home/.config/app
    [ "$(cat "$HOME/.config/app/state.json")" = state ]
    run dot doctor --only links
    [ "$status" -eq 0 ]
}

@test "a moved folder's leftover that differs from the repo is set aside, not lost" {
    moved_folder_setup
    echo mine >"$DOT_REPO/home/linux/.config/app/settings.json"
    run dot update --only links
    [ "$status" -eq 0 ]
    [[ "$output" == *"set aside"* ]]
    [ ! -e "$DOT_REPO/home/linux/.config/app" ]
    [ "$(cat "$(aside_dir)/repo/home/linux/.config/app/settings.json")" = mine ]
    assert_linked .config/app home/.config/app
}

@test "a new copy not committed yet is never merged or moved, only reported" {
    git -C "$DOT_REPO" init -q -b main
    git -C "$DOT_REPO" add -A
    git -C "$DOT_REPO" -c user.name=t -c user.email=t@t commit -qm init
    echo override >"$DOT_REPO/home/linux/.zshrc"
    run dot doctor --only links
    [ "$status" -eq 1 ]
    [[ "$output" == *"more than one package: .zshrc"* ]]
    run dot update --only links
    [ "$status" -eq 1 ]
    [[ "$output" == *"so it is not linked: .zshrc"* ]]
    [ "$(cat "$DOT_REPO/home/linux/.zshrc")" = override ]
    [ ! -e "$HOME/.local/state/dot/leftovers" ]
}

@test "dry run doesn't merge a moved folder's leftovers" {
    moved_folder_setup
    run dot update --dry-run --only links
    [ "$status" -eq 0 ]
    [[ "$output" == *"would merge leftover"* ]]
    [ -f "$DOT_REPO/home/linux/.config/app/state.json" ]
}

@test "a container that is a symlink is an error" {
    mkdir -p "$TEST_ROOT/elsewhere"
    ln -s "$TEST_ROOT/elsewhere" "$HOME/.config"
    run dot init --only links
    [ "$status" -eq 1 ]
    [[ "$output" == *"must be a real directory"* ]]
}

@test "dry run changes nothing" {
    echo machine >"$HOME/.zshrc"
    run dot init --dry-run --only links
    [ "$status" -eq 0 ]
    [ ! -L "$HOME/.zshrc" ]
    [ ! -e "$HOME/.config" ]
}

@test "running twice changes nothing and doctor passes" {
    dot init --only links
    run dot init --only links
    [ "$status" -eq 0 ]
    [[ "$output" != *"replacing"* ]]
    run dot doctor --only links
    [ "$status" -eq 0 ]
    [[ "$output" == *"links are correct"* ]]
}
