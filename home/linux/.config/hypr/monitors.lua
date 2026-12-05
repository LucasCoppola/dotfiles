-- Hyprland owns output modes and scales. hypr/dock-displays.lua turns the
-- laptop panel off while an external monitor is enabled and back on without one.
local omarchy_gdk_scale = 1
local omarchy_monitor_scale = 1

hl.env("GDK_SCALE", tostring(omarchy_gdk_scale))
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = omarchy_monitor_scale })
hl.monitor({ output = "DP-1", mode = "1920x1080@74.97", position = "auto", scale = omarchy_monitor_scale })
-- Keep this a literal one-line hl.monitor call: Omarchy's monitor watcher reads
-- the panel's scale and position from this file as text, and falls back to the
-- catch-all scale above when it cannot find this line.
hl.monitor({ output = "eDP-1", mode = "1920x1080@60.049", position = "0x0", scale = 1.333333 })
require("hypr.dock-displays").setup_dock_displays("eDP-1")
