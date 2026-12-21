M = {}

M.saved_monitors = {
  { output = "", mode = "preferred", scale = 1 },
  {
    output = "desc:Microstep G",
    mode = "2560x1440@60",
    position = "3440x0",
    scale = 1,
  },
  {
    output = "desc:Microstep MSI MP341CQ",
    mode = "3440x1440@100",
    position = "0x0",
    scale = 1,
  },
}

function M.setup()
  for _, monitor in ipairs(M.saved_monitors) do
    hl.monitor(monitor)
  end

  M.external_monitor_connected()

  for _, monitor in ipairs(hl.get_monitors()) do
    M.apply_ultrawide_layout(monitor)
  end

  hl.on("monitor.added", M.apply_ultrawide_layout)
  hl.on("monitor.added", M.update_builtin)
  hl.on("monitor.removed", M.update_builtin)
end

function M.external_monitor_connected()
  local ls = io.popen("ls -d /sys/class/drm/card*-*/")
  if not ls then return false end
  local found = false
  for dir in ls:lines() do
    if not dir:find("eDP") then
      local f = io.open(dir .. "status")
      if f then
        found = f:read("l") == "connected"
        f:close()
      end
      if found then break end
    end
  end
  ls:close()
  return found
end

function M.update_builtin() hl.monitor({ output = "eDP-1", disabled = M.external_monitor_connected() }) end

-- Ultrawide monitors use the scrolling layout with two-thirds-wide columns.
local ULTRAWIDE_ASPECT = 2.3 -- 21:9 is about 2.33, 16:9 is about 1.78

function M.apply_ultrawide_layout(monitor)
  if not monitor or monitor.height == 0 then return end
  if monitor.width / monitor.height < ULTRAWIDE_ASPECT then return end
  hl.workspace_rule({
    workspace = "m[" .. monitor.name .. "]",
    layout = "scrolling",
  })
end

function M.swap_workspace_right()
  local focused = hl.get_active_monitor()
  if not focused then return end

  local monitors = hl.get_monitors()
  if #monitors < 2 then return end

  table.sort(monitors, function(a, b)
    if a.x ~= b.x then return a.x < b.x end
    return a.y < b.y
  end)

  local index
  for i, monitor in ipairs(monitors) do
    if monitor.name == focused.name then
      index = i
      break
    end
  end
  if not index then return end

  local neighbour = monitors[index % #monitors + 1]
  hl.dispatch(hl.dsp.workspace.swap_monitors({ monitor1 = focused.name, monitor2 = neighbour.name }))
end

return M
