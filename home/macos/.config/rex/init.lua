-- Rex keybindings. Prefix is ctrl+space: "ctrl+space>c" means press ctrl+space, then c.
-- Daily keys live on the prefix; everything else is in the command palette (prefix p).
-- Built-in, no prefix: ctrl+tab / ctrl+shift+tab cycle tabs.

-- Theme: Rex keeps themes in app settings, so import the tracked file from the palette.
-- From github.com/dmmulroy/.dotfiles (home/.config/rex/dmmulroy/import_theme.lua).
rex.action({
  name = "import_catppuccin_macchiato",
  title = "Import Catppuccin Macchiato Theme",
  run = function()
    rex.client.queue("client.theme.import", {
      path = os.getenv("HOME") .. "/.config/rex/themes/catppuccin-macchiato",
    })
  end,
})

-- Close pane: pane.close leaves an empty tab behind its last pane, so close the tab then.
-- From github.com/dmmulroy/.dotfiles (home/.config/rex/dmmulroy/close_pane_or_tab.lua).
rex.action({
  name = "close_pane_or_tab",
  title = "Close Pane (or Tab if Last Pane)",
  run = function(ctx)
    local view = rex.session.view({})
    for _, w in ipairs((view and view.windows) or {}) do
      local count, here = 0, false
      for _, layer in ipairs(w.layers or {}) do
        for _, block in ipairs(layer.blocks or {}) do
          count = count + 1
          here = here or block.block_id == ctx.block_id
        end
      end
      if here then
        rex.client.queue(count <= 1 and "client.tab.close" or "pane.close", {})
        return
      end
    end
    rex.client.queue("pane.close", {})
  end,
})

-- ctrl+h/j/k/l: move between Rex panes, or let nvim have the key when it's in the
-- foreground (nvim calls `rex focus` at its edge: nvim/lua/user/keymaps.lua). At the
-- outer edge the key falls through, so shell ctrl+l still clears.
-- From github.com/dmmulroy/.dotfiles (home/.config/rex/dmmulroy/smart_splits.lua).
local vim_names = { vi = true, vim = true, nvim = true, view = true, vimdiff = true, nvimdiff = true }
local function foreground_is_vim(ctx)
  local proc = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
  local fg = proc and proc.foreground
  if not fg then
    return false
  end
  for _, s in ipairs({ fg.name or "", (fg.argv0 or ""):match("[^/]*$") or "" }) do
    if vim_names[s:lower()] then
      return true
    end
  end
  return false
end
for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, function(ctx)
    if foreground_is_vim(ctx) then
      return false
    end
    local before = rex.session.view({})
    local after = rex.session.focus_direction({ direction = direction })
    return before ~= nil and after ~= nil and after.revision ~= before.revision
  end)
end

local prefix = "ctrl+space"
local function p(key, action, args)
  rex.bind(prefix .. ">" .. key, action, args)
end

-- Programs that use ctrl+space themselves still get it on a double press.
p("ctrl+space", "pane.send_key", { key = "ctrl+space" })

-- Sessions
p("s", "session.switch")
p("n", "session.new")
p("shift+x", "session.close")

-- Tabs: q w e r t go to tabs 1-5 (no number row on the keyboard).
p("c", "client.tab.new")
for i, key in ipairs({ "q", "w", "e", "r", "t" }) do
  p(key, "client.tab.goto", { index = i })
end

-- Panes (ctrl+d in the shell closes a pane; x is the fallback)
p("v", "pane.split", { direction = "right" })
p("-", "pane.split", { direction = "down" })
p("m", "pane.zoom")
p("x", "close_pane_or_tab")
for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  p(key, "pane.focus", { direction = direction })
end

-- Resize mode: hjkl or arrows resize, = balances, enter/escape leave.
rex.mode("resize", { exclusive = true })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
rex.bind("resize/=", "pane.balance")
for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("resize/" .. key, "pane.resize", { direction = direction })
  rex.bind("resize/" .. direction, "pane.resize", { direction = direction })
end
p("shift+m", "client.mode.enter", { name = "resize" })

-- Everything else: search it by name.
p("p", "client.palette.toggle")
