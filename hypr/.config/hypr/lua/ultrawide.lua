-- Ultrawide monitors use the scrolling layout with two-thirds-wide columns.
local ULTRAWIDE_ASPECT = 2.3 -- 21:9 is about 2.33, 16:9 is about 1.78

-- Only workspaces on an ultrawide use the scrolling layout, so this global affects nothing else.
hl.config({
  scrolling = {
    column_width = 2 / 3,
  },
})

local function apply_ultrawide_layout(monitor)
  if not monitor or monitor.height == 0 then return end
  if monitor.width / monitor.height < ULTRAWIDE_ASPECT then return end
  hl.workspace_rule({
    workspace = "m[" .. monitor.name .. "]",
    layout = "scrolling",
  })
end

for _, monitor in ipairs(hl.get_monitors()) do
  apply_ultrawide_layout(monitor)
end
hl.on("monitor.added", apply_ultrawide_layout)
