# dot

Sets up, updates and checks a machine (macOS, Omarchy) from this repo. Bash 3.2
compatible, so it runs on a fresh Mac, and needs nothing but git.

```sh
dot init               # set up this machine (safe to run again)
dot update             # pull, relink, install what is missing, update extras
dot doctor             # check everything; exits 1 when something needs attention
dot init --dry-run     # print what would change
dot doctor --only mise # limit any command to some components
```

## Components

`init`, `update` and `doctor` walk the same list (`DOT_COMPONENTS` in
`lib/components.sh`). Each component is one file in `lib/components/` with up to
three functions: `component_<name>_install`, `_update` and `_check`.

| Component | Does |
| --- | --- |
| `package_manager` | Homebrew on macOS (installs it); checks for yay on Omarchy |
| `repo` | Pulls on update, keeping uncommitted changes; skips when they overlap with incoming ones |
| `links` | Links `home/` into `~`, and `home/linux/` or `home/macos/` on that OS |
| `packages` | Installs what is missing from `packages/`; reports what is untracked. Never uninstalls |
| `mise` | Installs missing mise tools; doctor checks mise health and finds competing commands on PATH |
| `zsh` | oh-my-zsh, its two extra plugins, zsh as login shell |
| `github` | SSH key, uploads it with `gh`, switches this repo's remote to SSH |
| `agents` | Pi extensions and skills (skill updates are left uncommitted for review) |
| `nvim` | Syncs lazy.nvim plugins on update |
| `macos_defaults` | Writes `home/macos/.config/macos-defaults/<domain>.conf` with `defaults write`, only what differs; doctor reports drift. macOS only |

A failure in `package_manager` or `links` stops the run; the rest warn and continue.

On Omarchy, the mise component runs from `$HOME` so host setup doesn't pick up
an unrelated project's tool requests. Doctor still inspects the caller's PATH:
it shows the first entry for competing providers and reports an unresolved mise
shim ahead of another provider separately. It does not run the commands it checks.

## Rules

- **One owner per tool, per OS.** Use mise for development runtimes and selected
  CLIs (`home/.config/mise/config.toml`), and brew/yay for system packages. On
  Omarchy, keep tools it ships by default (such as Pi) with the system package
  manager; don't add a mise copy. A system runtime required by other packages
  can coexist with a mise development runtime, as with Node. For an extra mise
  tool, try `mise use -g <tool>` or `mise use -g github:owner/repo`; curl installers
  are a last resort and become a component.
- **Updates:** run `dot update` yourself, on both OSes. It never runs on its own,
  and `omarchy update` doesn't call it. On Linux, system package upgrades stay
  with `omarchy update` (Omarchy blocks partial upgrades); on macOS, `dot update`
  upgrades the Brewfile. mise tools update themselves daily, skipping releases
  younger than 3 days.
- **Pulling** keeps your uncommitted changes (`git pull --rebase --autostash`),
  unless the incoming commits touch a file you changed. Then it doesn't pull,
  and names the files, so git never writes conflict markers into a live config.

## macOS settings

One file per defaults domain in `home/macos/.config/macos-defaults/`, named after it
(`com.apple.dock.conf`, `NSGlobalDomain.conf` for system-wide ones). Each line is
`KEY TYPE VALUE`; TYPE is `string`, `int`, `float`, `bool`, or `plist` for a raw
fragment (`<data>…</data>`, `<array>…</array>`). Find a key by diffing
`defaults read <domain>` before and after changing it in the app.

Prefer an app's own config file (linked from `home/`) when it has one; use defaults
only when it doesn't.

## After `dot init` on a new Mac

Not scriptable (macOS permissions) or needs you:

1. Grant Accessibility to AeroSpace (it asks on first launch).
2. Log out and back in, for key repeat, trackpad and Spaces.
3. Open Tinycast once and grant what it asks for.

## Linking

Directories are linked whole, so files created inside them (new skills, app
state) land in the repo. Containers that many apps write into (`.config`,
`.local`, `.local/bin`, `.local/share`, `.local/state`) stay real directories;
their entries are linked one by one. Links are made before anything is installed,
so installers find a linked directory rather than creating a real one.

When something is already at a link's place:

| Found | `init` | `update` |
| --- | --- | --- |
| A file, or a wrong/old symlink | Replaced (the repo version is in git) | Replaced |
| A directory of links into the repo | Folded into one link | Folded |
| A directory identical to the OS default (Omarchy config, `/etc/skel`) | Replaced | Reported |
| A directory with anything else | Asks; left in place without a terminal | Reported |

## Tests

```sh
dot/tests/run-tests             # shellcheck + bats (both from mise)
dot/tests/check-package-names   # every arch.txt name still exists (needs pacman)
```

CI (`.github/workflows/dot.yml`) runs both monthly and runs a real `dot init` on a
macOS runner.
