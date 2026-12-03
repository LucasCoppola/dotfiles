-- Dock display policy: external monitors only while docked, laptop panel when
-- undocked. Runs inside Hyprland, so it reloads with the config and needs no
-- background script. See dock-displays.md.
local M = {}

-- Delays after a monitor event. The USB-C hub's DisplayPort link can flap
-- (i915 AUX timeouts, failed link training) after the first event, so re-check
-- what is actually enabled instead of trusting that one event.
M.recheck_delays_ms = { 300, 2000, 5000 }

local internal_output
local pending_timers = {}

local function is_external(name)
  return name ~= "FALLBACK"
    and not name:match("^eDP%-")
    and not name:match("^LVDS%-")
    and not name:match("^DSI%-")
end

-- hl.get_monitors() lists enabled outputs only.
local function enabled_outputs()
  local internal_enabled, external_enabled = false, false
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name == internal_output then
      internal_enabled = true
    elseif is_external(monitor.name) then
      external_enabled = true
    end
  end
  return internal_enabled, external_enabled
end

-- Applies the policy to the current outputs; a no-op when it already holds.
function M.reconcile_dock_displays()
  local internal_enabled, external_enabled = enabled_outputs()
  if external_enabled and internal_enabled then
    hl.monitor({ output = internal_output, disabled = true })
  elseif not external_enabled and not internal_enabled then
    hl.monitor({ output = internal_output, disabled = false })
  end
end

-- Each new event restarts the checks, so a flapping link settles on its final state.
function M.schedule_dock_display_checks()
  for _, timer in ipairs(pending_timers) do timer:set_enabled(false) end
  pending_timers = {}
  for _, delay in ipairs(M.recheck_delays_ms) do
    pending_timers[#pending_timers + 1] = hl.timer(M.reconcile_dock_displays, { timeout = delay, type = "oneshot" })
  end
end

-- Call after the panel's own hl.monitor rule. Rules for the same output merge,
-- so this only adds `disabled` and keeps that rule's mode, position and scale.
function M.setup_dock_displays(output)
  internal_output = output
  pending_timers = {}

  -- On a reload the monitors already exist, so start in the right state rather
  -- than flashing the panel on. On first launch none are listed yet; the
  -- monitor.added events that follow apply the policy.
  local _, external_enabled = enabled_outputs()
  hl.monitor({ output = internal_output, disabled = external_enabled })

  hl.on("monitor.added", M.schedule_dock_display_checks)
  hl.on("monitor.removed", M.schedule_dock_display_checks)
  hl.on("config.reloaded", M.schedule_dock_display_checks)
end

return M
