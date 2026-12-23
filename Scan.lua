-- Scan: learns nodes from the game's own herb and ore dots.
-- Add-ons are not told where those dots are, but this client's minimap can be asked what is under any point
-- (Minimap:UpdateMouseoverAtPoint, then C_TooltipInfo.GetMinimapMouseover). So a grid of points is probed a few
-- per frame; neighbouring points that name the same node become one dot; a dot seen in two sweeps is learned.
-- It only runs while Find Herbs or Find Minerals is on, never in combat, never with the mouse over the minimap.
local ADDON_NAME, N = ...
local Scan = {}
N.Scan = Scan

local GRID_STEP = 8            -- minimap units between probes
local MAX_GRID_POINTS = 600
local PROBES_PER_FRAME = 30
local FRAME_BUDGET_MS = 0.35
local SWEEP_SECONDS = 0.75
local IDLE_SWEEP_SECONDS = 4
local PER_DOT_POINTS = 9       -- about how many grid points one dot covers
local MAX_SPLIT = 6
local CONFIRM_SWEEPS = 2       -- sweeps a new dot must be seen in before it is learned
local CONFIRM_YARDS = 12
local MISSES_TO_DOWN = 2
local BLIND_SWEEPS = 3
local JITTER = { { 0, 0 }, { 0.5, 0 }, { 0, 0.5 }, { 0.5, 0.5 } }
local NEIGHBOURS = { -1025, -1024, -1023, -1, 1, 1023, 1024, 1025 }

Scan.dots = {}                 -- the last finished sweep: { l = label, x, y }
Scan.stats = { sweeps = 0, probes = 0, ms = 0, worst = 0, answered = 0, named = 0 }

local pendingDots = {}         -- dots seen once, waiting for a second sweep
local MINIMAP_DIAMETERS = {
    outdoor = { [0] = 466.67, 400, 333.33, 266.67, 200, 133.33 },
    indoor = { [0] = 300, 250, 200, 150, 100, 75 },
}

local function readable(v) return not N.IsSecret(v) end
local function clock() return debugprofilestop and debugprofilestop() or nil end
local function inCombat() return InCombatLockdown and InCombatLockdown() end
local function wipe2(t) for k in pairs(t) do t[k] = nil end end

function Scan.IsSupported()
    return Minimap ~= nil and type(Minimap.UpdateMouseoverAtPoint) == "function"
        and C_TooltipInfo ~= nil and type(C_TooltipInfo.GetMinimapMouseover) == "function"
end

---------------------------------------------------------------------------
-- Minimap geometry
---------------------------------------------------------------------------
function Scan.Radius()
    if C_Minimap and C_Minimap.GetViewRadius then
        local r = C_Minimap.GetViewRadius()
        if N.Finite(r) and r > 0 then return r end
    end
    local zoom = Minimap:GetZoom() or 0
    local indoors = IsIndoors and IsIndoors() or false
    local out, inn = tonumber(N.GetCVar("minimapZoom")), tonumber(N.GetCVar("minimapInsideZoom"))
    if out and inn and out ~= inn then indoors = (zoom == inn) end
    local d = (indoors and MINIMAP_DIAMETERS.indoor or MINIMAP_DIAMETERS.outdoor)[zoom]
    return d and d / 2 or 180
end

-- Where the minimap is looking. One table is reused: read it before the next call.
local projection = {}
function Scan.Projection()
    local mapID, px, py = N.PlayerPosition()
    if not mapID or not Minimap then return nil end
    local rotate = N.GetCVar("rotateMinimap") == "1"
    local facing = 0
    if rotate and GetPlayerFacing then facing = GetPlayerFacing() end
    if not N.Finite(facing) then return nil end
    local p = projection
    p.mapID, p.px, p.py = mapID, px, py
    p.w, p.h = N.MapSize(mapID)
    p.radius = Scan.Radius()
    p.halfW, p.halfH = Minimap:GetWidth() * 0.5, Minimap:GetHeight() * 0.5
    p.rotate, p.facing = rotate, facing
    p.cos, p.sin = math.cos(facing), math.sin(facing)
    return p
end

-- map position -> minimap units from its centre, and yards away
function Scan.Project(p, x, y)
    local east, north = (x - p.px) * p.w, -(y - p.py) * p.h
    local dist = math.sqrt(east * east + north * north)
    local sx, sy = east, north
    if p.rotate then
        sx = east * p.cos - north * p.sin
        sy = east * p.sin + north * p.cos
    end
    return (sx / p.radius) * p.halfW, (sy / p.radius) * p.halfH, dist
end

-- minimap units from its centre -> map position
function Scan.Unproject(p, ux, uy)
    local sx, sy = (ux / p.halfW) * p.radius, (uy / p.halfH) * p.radius
    local east, north = sx, sy
    if p.rotate then
        east = sx * p.cos + sy * p.sin
        north = sy * p.cos - sx * p.sin
    end
    return p.px + east / p.w, p.py - north / p.h
end

---------------------------------------------------------------------------
-- Tracking and pausing
---------------------------------------------------------------------------
local tracking = { M = true, H = true }
local trackingAt = -10
function Scan.TrackingOn()
    local now = GetTime()
    if now - trackingAt < 2 then return tracking end
    trackingAt = now
    local count = C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetNumTrackingTypes()
    if not (C_Minimap and C_Minimap.GetTrackingInfo and N.Finite(count)) then
        tracking.M, tracking.H = true, true      -- cannot tell, so look anyway
        return tracking
    end
    tracking.M, tracking.H = false, false
    for i = 1, count do
        local info = C_Minimap.GetTrackingInfo(i)
        if info and readable(info) and readable(info.active) and info.active and readable(info.spellID) then
            if info.spellID == N.TRACKING.M then tracking.M = true end
            if info.spellID == N.TRACKING.H then tracking.H = true end
        end
    end
    return tracking
end

function Scan.IsEnabled()
    return Scan.IsSupported() and N.db and N.db.scan
end

function Scan.Pause()
    if not Scan.IsEnabled() then return "off" end
    if not Minimap:IsVisible() then return "hidden" end
    local t = Scan.TrackingOn()
    if not (t.M or t.H) then return "tracking" end
    if inCombat() then return "combat" end
    if Minimap.IsMouseOver and Minimap:IsMouseOver() then return "mouse" end
    return nil
end

---------------------------------------------------------------------------
-- A sweep
---------------------------------------------------------------------------
local sweep, grid
local wait, interval, jitter = 0.15, SWEEP_SECONDS, 0
local hits, cells, stacks = {}, {}, {}   -- by label
local nameLists = {}
local blindCount = 0
Scan.ready, Scan.mapID, Scan.blind = false, nil, false

local function getGrid(halfW, halfH, j)
    local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
    local key = table.concat({ halfW, halfH, j, tostring(square) }, ":")
    if grid and grid.key == key then return grid end
    local step = GRID_STEP
    local area = square and (4 * halfW * halfH) or (math.pi * halfW * halfH)
    if area / (step * step) > MAX_GRID_POINTS then step = math.sqrt(area / MAX_GRID_POINTS) end
    local g = { key = key, step = step, x = {}, y = {}, cell = {}, probed = {}, count = 0 }
    local shift = JITTER[j]
    local cols, rows = math.floor(halfW / step) + 1, math.floor(halfH / step) + 1
    local edgeX, edgeY = halfW - 2, halfH - 2
    for c = -cols, cols do
        for r = -rows, rows do
            local dx, dy = (c + shift[1]) * step, (r + shift[2]) * step
            local inside
            if square then inside = math.abs(dx) <= edgeX and math.abs(dy) <= edgeY
            else inside = ((dx / edgeX) ^ 2) + ((dy / edgeY) ^ 2) <= 1 end
            if inside then
                local n = g.count + 1
                g.count = n
                g.x[n], g.y[n] = dx, dy
                local cell = (c + 512) * 1024 + (r + 512)
                g.cell[n] = cell
                g.probed[cell] = true
            end
        end
    end
    grid = g
    return g
end

-- names in one tooltip line: one per row, without colour, icon or link codes
local lineCount = 0
local function namesIn(text)
    local list = nameLists[text]
    if list then return list end
    list = {}
    for row in text:gsub("|n", "\n"):gmatch("[^\n]+") do
        local name = row:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h", ""):gsub("|h", "")
        name = name:match("^%s*(.-)%s*$")
        if name ~= "" then list[#list + 1] = name end
    end
    if lineCount >= 300 then wipe2(nameLists) lineCount = 0 end
    nameLists[text] = list
    lineCount = lineCount + 1
    return list
end

local function lineText(line)
    if not readable(line) or type(line) ~= "table" then return nil end
    local text = line.leftText
    if text == nil and type(line.args) == "table" then
        for _, arg in ipairs(line.args) do
            if readable(arg) and type(arg) == "table" and arg.field == "leftText" then text = arg.stringVal break end
        end
    end
    if text ~= nil and readable(text) and type(text) == "string" then return text end
end

local members = {}
local function groupMembers()
    wipe2(members)
    if not UnitName then return members end
    local function add(unit)
        if UnitExists and UnitExists(unit) then
            local nm, second = UnitName(unit)
            if nm and readable(nm) then
                members[nm] = true
                if type(second) == "string" and readable(second) and second ~= "" then members[nm .. " " .. second] = true end
            end
        end
    end
    for i = 1, 4 do add("party" .. i) end
    if IsInRaid and IsInRaid() then for i = 1, 40 do add("raid" .. i) end end
    return members
end

local function probe(screenX, screenY, dx, dy, cell, p)
    Minimap:UpdateMouseoverAtPoint(screenX, screenY)
    local data = C_TooltipInfo.GetMinimapMouseover()
    local lines = data and readable(data) and data.lines
    if not lines or not readable(lines) then return end
    sweep.answered = sweep.answered + 1
    if #sweep.samples < 3 then
        local line = lines[1] and lineText(lines[1])
        if line and not sweep.sampled[line] then sweep.sampled[line] = true sweep.samples[#sweep.samples + 1] = line end
    end
    local x, y
    for _, line in ipairs(lines) do
        local text = lineText(line)
        if text then
            for _, name in ipairs(namesIn(text)) do
                local m = N.MaterialForName(name)
                if m and not sweep.members[name] then
                    if not x then x, y = Scan.Unproject(p, dx, dy) end
                    local label = m.label
                    local pts, cl, st = hits[label], cells[label], stacks[label]
                    if not pts then pts, cl, st = {}, {}, {} hits[label], cells[label], stacks[label] = pts, cl, st end
                    local last = #cl
                    if cl[last] ~= cell then
                        cl[last + 1], st[last + 1] = cell, 1
                        pts[#pts + 1], pts[#pts + 2] = x, y
                    else
                        st[last] = st[last] + 1
                    end
                end
            end
        end
    end
    if x then sweep.named = sweep.named + 1 end
end

local function groupCells(cl)
    local byCell, groups, seen = {}, {}, {}
    for i, c in ipairs(cl) do byCell[c] = i end
    for i, c in ipairs(cl) do
        if not seen[i] then
            local group, queue = {}, { c }
            seen[i] = true
            while #queue > 0 do
                local cur = table.remove(queue)
                group[#group + 1] = byCell[cur]
                for _, off in ipairs(NEIGHBOURS) do
                    local o = byCell[cur + off]
                    if o and not seen[o] then seen[o] = true queue[#queue + 1] = cl[o] end
                end
            end
            groups[#groups + 1] = group
        end
    end
    return groups
end

-- k-means over a group's grid points
local function cluster(cols, rows, group, k, slot)
    local sx, sy = 0, 0
    for _, i in ipairs(group) do sx, sy = sx + cols[i], sy + rows[i] end
    local centres = { { sx / #group, sy / #group } }
    if k > 1 then
        local seeds = {}
        while #seeds < k do
            local far, farD
            for _, i in ipairs(group) do
                local near = math.huge
                for _, c in ipairs(#seeds > 0 and seeds or centres) do
                    near = math.min(near, (cols[i] - c[1]) ^ 2 + (rows[i] - c[2]) ^ 2)
                end
                if not farD or near > farD then far, farD = i, near end
            end
            seeds[#seeds + 1] = { cols[far], rows[far] }
        end
        centres = seeds
    end
    for round = 1, (k > 1 and 6 or 1) do
        local sums = {}
        for s = 1, k do sums[s] = { 0, 0, 0 } end
        for _, i in ipairs(group) do
            local best, bestD
            for s, c in ipairs(centres) do
                local d = (cols[i] - c[1]) ^ 2 + (rows[i] - c[2]) ^ 2
                if not bestD or d < bestD then best, bestD = s, d end
            end
            slot[i] = best
            local sum = sums[best]
            sum[1], sum[2], sum[3] = sum[1] + cols[i], sum[2] + rows[i], sum[3] + 1
        end
        if round < 6 and k > 1 then
            for s, sum in ipairs(sums) do if sum[3] > 0 then centres[s] = { sum[1] / sum[3], sum[2] / sum[3] } end end
        end
    end
    return centres
end

-- one group of points naming the same node -> the dots that explain it (map positions)
local function fit(pts, cl, st, group)
    local cols, rows = {}, {}
    local least = 1
    for _, i in ipairs(group) do
        local c = cl[i]
        cols[i], rows[i] = math.floor(c / 1024) - 512, (c % 1024) - 512
        least = math.max(least, st[i] or 1)
    end
    -- about PER_DOT_POINTS grid points make one dot; a point named twice means at least two stacked
    local k = math.min(MAX_SPLIT, #group, math.max(least, math.floor(#group / PER_DOT_POINTS + 0.5), 1))
    local slot = {}
    local centres = cluster(cols, rows, group, k, slot)
    local sums = {}
    for _, i in ipairs(group) do
        local s = slot[i]
        local sum = sums[s]
        if not sum then sum = { 0, 0, 0 } sums[s] = sum end
        sum[1], sum[2], sum[3] = sum[1] + pts[i * 2 - 1], sum[2] + pts[i * 2], sum[3] + 1
    end
    local found = {}
    for s = 1, #centres do
        local sum = sums[s]
        if sum then found[#found + 1] = { sum[1] / sum[3], sum[2] / sum[3] } end
    end
    return found
end

local function finishSweep(p)
    local newDots = {}
    for label, cl in pairs(cells) do
        for _, group in ipairs(groupCells(cl)) do
            for _, pos in ipairs(fit(hits[label], cl, stacks[label], group)) do
                newDots[#newDots + 1] = { l = label, x = pos[1], y = pos[2] }
            end
        end
    end
    -- the minimap named nothing at all across several sweeps: it cannot be read here
    if sweep.answered == 0 then
        blindCount = blindCount + 1
        if blindCount >= BLIND_SWEEPS then Scan.blind = true end
    else
        blindCount, Scan.blind = 0, false
    end
    local st = Scan.stats
    st.sweeps, st.answered, st.named = st.sweeps + 1, st.answered + sweep.answered, st.named + sweep.named
    Scan.lastSamples = sweep.samples

    wipe2(Scan.dots)
    for _, d in ipairs(newDots) do Scan.dots[#Scan.dots + 1] = d end
    Scan.ready, Scan.mapID = true, sweep.mapID

    -- learn: a dot seen in CONFIRM_SWEEPS sweeps in a row becomes a node
    local keep = {}
    for _, d in ipairs(newDots) do
        local known = N.FindNode(sweep.mapID, d.l, d.x, d.y)
        if known then
            N.Learn(sweep.mapID, d.l, d.x, d.y, "up")
        else
            local match
            for _, pd in ipairs(pendingDots) do
                if pd.l == d.l and pd.mapID == sweep.mapID and N.Yards(pd.mapID, pd.x, pd.y, d.x, d.y) <= CONFIRM_YARDS then match = pd break end
            end
            if match then
                match.x, match.y, match.n = (match.x + d.x) / 2, (match.y + d.y) / 2, match.n + 1
                if match.n >= CONFIRM_SWEEPS then
                    N.Learn(sweep.mapID, d.l, match.x, match.y, "up")
                else
                    keep[#keep + 1] = match
                end
            else
                keep[#keep + 1] = { l = d.l, mapID = sweep.mapID, x = d.x, y = d.y, n = 1 }
            end
        end
    end
    wipe2(pendingDots)
    for _, k in ipairs(keep) do pendingDots[#pendingDots + 1] = k end

    -- a known node well inside the minimap with no dot on it (for a profession being tracked) is not up
    local list = N.ZoneList(sweep.mapID)
    if list and not Scan.blind then
        local t = Scan.TrackingOn()
        local reach = sweep.radius * 0.8
        for _, node in ipairs(list) do
            local m = N.BY_LABEL[node.l]
            if m and t[m.prof] then
                local _, _, dist = Scan.Project(p, node.x, node.y)
                if dist <= reach then
                    local seen = false
                    for _, d in ipairs(newDots) do
                        if d.l == node.l and N.Yards(sweep.mapID, d.x, d.y, node.x, node.y) <= CONFIRM_YARDS then seen = true break end
                    end
                    if seen then
                        node.miss = 0
                        if node.up ~= true then node.up, node.upAt = true, time() end
                    else
                        node.miss = (node.miss or 0) + 1
                        if node.miss >= MISSES_TO_DOWN and node.up ~= false then node.up, node.upAt = false, time() end
                    end
                end
            end
        end
    end

    sweep = nil
    local moving = true
    if Scan.lastPX then moving = N.Yards(p.mapID, Scan.lastPX, Scan.lastPY, p.px, p.py) > 2 end
    Scan.lastPX, Scan.lastPY = p.px, p.py
    interval = moving and SWEEP_SECONDS or math.min(IDLE_SWEEP_SECONDS, (interval or SWEEP_SECONDS) * 1.6)
    wait = interval
    N.Fire("scan")
end

local function begin(p)
    jitter = (jitter % #JITTER) + 1
    wipe2(hits) wipe2(cells) wipe2(stacks)
    sweep = {
        grid = getGrid(p.halfW, p.halfH, jitter), index = 1, mapID = p.mapID, radius = p.radius,
        answered = 0, named = 0, samples = {}, sampled = {}, members = groupMembers(),
    }
end

function Scan.Clear()
    local had = Scan.ready or #Scan.dots > 0
    wipe2(Scan.dots)
    Scan.ready, sweep = false, nil
    if had then N.Fire("scan") end
end

local function onUpdate(_, elapsed)
    if sweep then
        if not Scan.IsEnabled() then Scan.Clear() wait = 2 return end
        if (Minimap.IsMouseOver and Minimap:IsMouseOver()) or inCombat() then sweep = nil wait = 0.5 return end
        local p = Scan.Projection()
        if not p or p.mapID ~= sweep.mapID then sweep = nil wait = 0.15 return end
        if sweep.index > sweep.grid.count then
            local started = clock()
            finishSweep(p)
            if started then local s = clock() - started Scan.stats.ms = Scan.stats.ms + s Scan.stats.worst = math.max(Scan.stats.worst, s) end
            return
        end
        local started = clock()
        local cx, cy = Minimap:GetCenter()
        local scale = Minimap:GetEffectiveScale()
        local g = sweep.grid
        local probes = 0
        if Minimap.SetUsingSoftCursor then Minimap:SetUsingSoftCursor(true) end
        while sweep.index <= g.count and probes < PROBES_PER_FRAME do
            local i = sweep.index
            probe((cx + g.x[i]) * scale, (cy + g.y[i]) * scale, g.x[i], g.y[i], g.cell[i], p)
            sweep.index = i + 1
            probes = probes + 1
            if started and clock() - started >= FRAME_BUDGET_MS then break end
        end
        if Minimap.SetUsingSoftCursor then Minimap:SetUsingSoftCursor(false) end
        Scan.stats.probes = Scan.stats.probes + probes
        if started then local s = clock() - started Scan.stats.ms = Scan.stats.ms + s Scan.stats.worst = math.max(Scan.stats.worst, s) end
        return
    end
    wait = wait - elapsed
    if wait > 0 then return end
    local pause = Scan.Pause()
    if pause == "off" or pause == "tracking" or pause == "hidden" then Scan.Clear() wait = 2 return end
    if pause then wait = 0.5 return end
    local p = Scan.Projection()
    if not p then Scan.Clear() wait = 1 return end
    begin(p)
end

local function soon() interval = SWEEP_SECONDS wait = math.min(wait, 0.15) end

N.AddHook("loaded", function()
    if not Scan.IsSupported() then return end
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", onUpdate)
    f:SetScript("OnEvent", function(_, event) if event == "MINIMAP_UPDATE_TRACKING" then trackingAt = -10 end soon() end)
    for _, e in ipairs({ "MINIMAP_UPDATE_TRACKING", "MINIMAP_UPDATE_ZOOM", "LOOT_CLOSED", "ZONE_CHANGED_NEW_AREA" }) do pcall(f.RegisterEvent, f, e) end
end)

-- /forager scan
function Scan.Report()
    local P = N.Print
    if not Scan.IsSupported() then P("This client's minimap cannot be read, so the scan is off. Nodes are still learned when you gather.") return end
    local why = Scan.Pause()
    local st = Scan.stats
    P(("Scan: %s. Sweeps %d, probes %d, minimap answered %d times, named a node %d times."):format(
        why and ("paused (" .. why .. ")") or "running", st.sweeps, st.probes, st.answered, st.named))
    P(("Dots in the last sweep: %d. Cost %.1f ms total, worst frame %.2f ms."):format(#Scan.dots, st.ms, st.worst))
    if Scan.blind then P("The minimap has not answered for several sweeps, so it counts as unreadable here.") end
    if Scan.lastSamples and #Scan.lastSamples > 0 then P("First lines it was told: " .. table.concat(Scan.lastSamples, " | ")) end
    local t = Scan.TrackingOn()
    P(("Tracking: minerals %s, herbs %s. Turn on Find Minerals or Find Herbs to start."):format(t.M and "on" or "off", t.H and "on" or "off"))
end
