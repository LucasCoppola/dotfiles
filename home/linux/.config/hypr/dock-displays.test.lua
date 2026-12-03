-- Run: lua ~/.config/hypr/dock-displays.test.lua
-- Uses fake monitors and timers; never touches the desktop.
local source = debug.getinfo(1, "S").source:sub(2)
local module_path = source:gsub("dock%-displays%.test%.lua$", "dock-displays.lua")
local monitors_path = source:gsub("dock%-displays%.test%.lua$", "monitors.lua")

local laptop = { name = "eDP-1" }
local external = { name = "DP-1" }
local fallback = { name = "FALLBACK" }
local enabled, rules, hooks, timers = {}, {}, {}, {}

hl = {
  get_monitors = function() return enabled end,
  monitor = function(rule) rules[#rules + 1] = rule end,
  on = function(name, callback) hooks[name] = callback end,
  timer = function(callback, opts)
    local timer = { callback = callback, timeout = opts.timeout, active = true }
    function timer:set_enabled(value) self.active = value end
    timers[#timers + 1] = timer
    return timer
  end,
}

local function check(condition, description)
  assert(condition, "Dock displays regression: " .. description)
  print("PASS " .. description)
end
local function last_rule() return rules[#rules] end
local function fire_timers()
  local due = timers
  timers = {}
  for _, timer in ipairs(due) do
    if timer.active then timer.callback() end
  end
end
local function event(name)
  hooks[name]()
  fire_timers()
end

local dock = dofile(module_path)

-- Omarchy's watcher reads the panel's scale from monitors.lua as text (sed over
-- one-line hl.monitor calls, comments removed). Without that line it resets the
-- panel to the catch-all scale.
local monitors_file = assert(io.open(monitors_path, "r"))
local panel_scale
for raw_line in monitors_file:lines() do
  local line = raw_line:gsub("%-%-.*$", "")
  if line:match('^%s*hl%.monitor%(%{.*output%s*=%s*"eDP%-1"') then
    panel_scale = line:match("[{,;%s]scale%s*=%s*([%d%.]+)")
  end
end
monitors_file:close()
check(panel_scale == "1.333333", "monitors.lua keeps a literal eDP-1 rule Omarchy can read the scale from")

-- First launch: no monitors listed yet.
dock.setup_dock_displays("eDP-1")
check(last_rule().output == "eDP-1" and last_rule().disabled == false and last_rule().scale == nil,
  "first launch only sets disabled, so the panel's own rule keeps its scale")
check(hooks["monitor.added"] and hooks["monitor.removed"] and hooks["config.reloaded"], "monitor and reload events are handled")

enabled = { laptop, external }
event("monitor.added")
check(last_rule().output == "eDP-1" and last_rule().disabled == true, "docking disables the laptop panel")

enabled = { external }
local count = #rules
event("monitor.removed")
check(#rules == count, "the panel's own removal changes nothing")

enabled = { fallback }
event("monitor.removed")
check(last_rule().disabled == false, "undocking re-enables the panel even when only FALLBACK remains")

-- The panel came back on behind the policy's back while docked, with no new
-- event for the external display: the next check must still turn it off.
enabled = { laptop, external }
event("config.reloaded")
check(last_rule().disabled == true, "a missed or undone disable is corrected on the next check")

-- Flapping link: only the latest event's checks run.
enabled = { external }
hooks["monitor.removed"]()
hooks["monitor.added"]()
local active = 0
for _, timer in ipairs(timers) do if timer.active then active = active + 1 end end
check(active == #dock.recheck_delays_ms, "a new event cancels the previous event's pending checks")
timers = {}

-- Reload while docked starts with the panel already off (no flash).
enabled = { external }
dock.setup_dock_displays("eDP-1")
check(last_rule().disabled == true, "a docked reload starts with the panel disabled")
