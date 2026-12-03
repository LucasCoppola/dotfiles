# Dock displays

Docked: external monitors only. Undocked: laptop panel. `dock-displays.lua`
applies this inside Hyprland. `monitors.lua` calls it after the panel's rule.

Keep the panel's rule in `monitors.lua` as a literal one-line
`hl.monitor({ output = "eDP-1", ..., scale = ... })`. Omarchy's monitor watcher
reads the panel's scale and position from that text. Without the line, it falls
back to the catch-all `scale = 1` and resets the panel to it. The dock module only
adds `disabled`; Hyprland merges rules for the same output.

## Why not a script

The old `~/.local/bin/omarchy-auto-dock-monitor` socat watcher acted once per
`monitoradded` event (with retries at 0, 1 and 3 seconds) through Omarchy's
`internal-monitor-disable` toggle and a full reload. Two things made that
approach fragile:

- Omarchy's `omarchy-hyprland-monitor-watch` runs `omarchy-hyprland-monitor-internal recover`
  while docked. Recovery deletes that toggle whenever Hyprland briefly has no
  enabled external output, for example during the reloads the script caused.
- The USB-C hub's DisplayPort link flaps on this i915 laptop (AUX timeouts,
  `Failed to enable link training`, DP-1 connected → disconnected → connected).

The Lua policy checks what is enabled 0.3, 2 and 5 seconds after every monitor
event and config reload, and each new event restarts those checks. It sets the
panel with `hl.monitor({ disabled = ... })` and never uses Omarchy's toggle files,
so Omarchy's recovery has nothing to undo. A config reload computes the state
before loading the rule, so the panel does not flash on while docked.

Alternatives checked in December 2026: Omarchy 4.5 only handles lid-closed
clamshell. kanshi and shikane override Hyprland's rules over
wlr-output-management (see Hyprland discussion #15774). HyprDynamicMonitors
generates only hyprlang `.conf`; its Lua support is an open issue (#151).

## Limits

- An external output that is connected but fails to enable counts as undocked,
  so the panel stays on rather than leaving no screen.
- While docked, the policy turns the laptop panel back off at the next check
  if Omarchy's display controls re-enable it.

## Checks

```sh
lua ~/.config/hypr/dock-displays.test.lua
hyprctl reload && hyprctl configerrors
hyprctl monitors all | grep -E '^Monitor|disabled'
```

The test uses fake monitors and timers. For a real check, unplug and replug the hub
and wait about 5 seconds each time.
