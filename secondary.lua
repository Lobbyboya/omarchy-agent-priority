o.rebind("SUPER + SHIFT + code:49", "Secondary agent", "bash " .. os.getenv("HOME") .. "/.config/omarchy/plugins/io.github.lobbyboya.agent-priority/switch.sh open")
do
  local SECONDARY = "special:priority-secondary"
  local share, box = 0.5, 2
  local beside, below = nil, nil

  local function cover(side, bottom)
    if beside == side and below == bottom then return false end
    beside, below = side, bottom
    hl.workspace_rule({
      workspace = SECONDARY,
      gaps_in = 0,
      gaps_out = { top = 0, right = side, bottom = bottom, left = side },
      no_border = true,
    })
    return true
  end

  local function alone()
    local tiled = 0
    for _, w in ipairs(hl.get_workspace_windows(SECONDARY)) do
      if not w.floating then tiled = tiled + 1 end
    end
    return tiled <= 1
  end

  local function fit(m)
    if not m or not m.scale or m.scale <= 0 then return false end
    local width, height = m.width, m.height
    if m.transform % 2 == 1 then width, height = height, width end
    local r = m.reserved
    height = height / m.scale - r.top - r.bottom
    width = width / m.scale - r.left - r.right
    local tall = math.floor(height * share)
    local wide = width
    if alone() then wide = math.min(width, tall * box) end
    return cover(math.floor((width - wide) / 2), math.floor(height - tall))
  end

  local function refit(m)
    if fit(m or hl.get_active_monitor()) then hl.exec_scheduled_prop_refresh_immediately() end
  end

  cover(0, 0)
  fit(hl.get_active_monitor())

  hl.on("workspace.special_active", function(ws, mon)
    if ws and ws.name == SECONDARY then refit(mon) end
  end)
  local function recount()
    local ws = hl.get_workspace(SECONDARY)
    if ws and ws.visible then refit() end
  end
  hl.on("window.open", recount)
  hl.on("window.destroy", recount)
  hl.on("window.move_to_workspace", recount)
  hl.on("window.update_rules", recount)
  hl.on("monitor.layout_changed", function() refit() end)
end
