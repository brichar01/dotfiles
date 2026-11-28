-- SUPER + A cycles the active workspace through these layouts.
local NEXT_LAYOUT = {
  scrolling = "dwindle",
  dwindle = "master",
  master = "scrolling",
}

-- master is only reached through the cycle, so its globals set the centre-first layout.
hl.config({
  scrolling = {
    column_width = 2 / 3,
  },
  master = {
    orientation = "center",
    mfact = 0.45,
    slave_count_for_center_master = 0,
  },
})

-- At most one rule per workspace is enabled. Rules are reused so repeated presses do not pile up new ones.
local rules = {}

local function workspace_selector(workspace)
  if workspace.id and workspace.id > 0 then return tostring(workspace.id) end
  return "name:" .. workspace.name
end

local function cycle_layout()
  local workspace = hl.get_active_workspace()
  if not workspace then return end

  local selector = workspace_selector(workspace)
  local layout = NEXT_LAYOUT[workspace.tiled_layout] or "scrolling"
  rules[selector] = rules[selector] or {}

  for _, rule in pairs(rules[selector]) do
    rule:set_enabled(false)
  end
  if rules[selector][layout] then
    rules[selector][layout]:set_enabled(true)
  else
    rules[selector][layout] = hl.workspace_rule({ workspace = selector, layout = layout })
  end
end

hl.bind("SUPER + A", cycle_layout)
hl.bind("SUPER + equal", hl.dsp.layout("mfact +0.05"))
hl.bind("SUPER + minus", hl.dsp.layout("mfact -0.05"))
