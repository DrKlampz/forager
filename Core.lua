-- Forager: learns where ore and herb nodes are, shows them on the world map and minimap, and logs what you gather.
-- Core.lua holds settings, shared helpers, the node store, events and the slash command.
local ADDON_NAME, N = ...
N.name = ADDON_NAME

local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) end
N.IsSecret = IsSecret
local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
N.Trim = Trim

N.DEFAULTS = {
    worldMap = true,         -- pins on the world map
    minimap = { show = true, angle = 200 },   -- the minimap button
    spawns = true,           -- herb and ore spawn points from ForeverDB.net
    needProf = true,         -- only show herbs / ore for the professions this character has
    zoneInfo = true,         -- zone guide box on the world map
    minimapPins = true,      -- pins on the minimap
    scan = true,             -- read the game's own herb and ore dots to learn nodes
    pinSize = 14,            -- icon size on the world map
    miniPinSize = 14,        -- icon size on the minimap
    coverYards = 15,         -- a minimap pin hides when Find Minerals/Herbs shows a node within this many yards of it
    pinsFar = false,         -- icons on the world map when zoomed out to a continent or the world
    maxSpawn = 350,          -- most ForeverDB spawn points drawn on the world map at once
    showClassic = true,      -- also show Classic spawn points that nobody has seen in Forever
    pinAlpha = 1,
    fadeDown = true,         -- dim nodes that were seen gathered or missing recently
    respawnMinutes = 5,      -- how long a gathered node is shown dim
    hidden = {},             -- labels switched off: { Copper = true }
    route = true,            -- show the next node to visit
    routeLines = true,       -- draw the route on the world map
    tracker = true,          -- the small "next node" box
    trackerPos = {},
    trackerLock = false,
    keepSessions = 20,
    sessions = {},           -- finished outings, newest first
    debug = false,
}

N.nodes = nil   -- ForagerDB.nodes: [mapID] = list of { l = label, x, y, seen, n, up, upAt }

local function Merge(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            if k ~= "hidden" and k ~= "sessions" and k ~= "trackerPos" then Merge(dst[k], v) end
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

function N.Print(msg) print("|cff7fd06fForager:|r " .. tostring(msg)) end
local Print = N.Print

function N.Debug(msg)
    if not (N.db and N.db.debug) then return end
    print("|cff888888Forager debug:|r " .. tostring(msg))
end

local reported = {}
function N.ReportError(what, err)
    if N.Issue then N.Issue("lua", what, err) end
    if reported[what] then return end
    reported[what] = true
    Print(("|cffff5555Something went wrong in %s:|r %s"):format(what, tostring(err)))
end

local hooks, handlers = {}, {}
function N.AddHook(name, fn) hooks[name] = hooks[name] or {}; table.insert(hooks[name], fn) end
function N.Fire(name, ...)
    for _, fn in ipairs(hooks[name] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then N.ReportError("Forager (" .. name .. ")", err) end
    end
end
local frame = CreateFrame("Frame")
function N.On(event, fn)
    handlers[event] = handlers[event] or {}
    table.insert(handlers[event], fn)
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if (...) ~= ADDON_NAME then return end
        ForagerDB = ForagerDB or {}
        N.db = Merge(ForagerDB, N.DEFAULTS)
        ForagerDB.nodes = ForagerDB.nodes or {}
        N.nodes = ForagerDB.nodes
        N.Fire("loaded")
        return
    end
    for _, fn in ipairs(handlers[event] or {}) do
        local ok, err = pcall(fn, event, ...)
        if not ok then N.ReportError("Forager (" .. event .. ")", err) end
    end
end)
frame:RegisterEvent("ADDON_LOADED")

---------------------------------------------------------------------------
-- Positions
---------------------------------------------------------------------------
local function Finite(v) return not IsSecret(v) and type(v) == "number" and v == v and v > -math.huge and v < math.huge end
N.Finite = Finite

function N.GetCVar(name)
    local getter = C_CVar and C_CVar.GetCVar or GetCVar
    if getter then
        local v = getter(name)
        if not IsSecret(v) then return v end
    end
end

-- Which gathering professions this character has: { M = mining, H = herbalism }. nil when the game will not say, in which
-- case nothing is hidden. Checked from the professions list, the skill lines and the gathering spells, and kept a few seconds.
local HERB_SPELLS, MINE_SPELLS = { 2366, 2368, 3570, 11993, 28695, 2383 }, { 2575, 2576, 3564, 10248, 29354, 2580 }
local function knowsAny(ids)
    for _, id in ipairs(ids) do
        local k = (C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(id))
            or (IsSpellKnown and IsSpellKnown(id)) or (IsPlayerSpell and IsPlayerSpell(id))
        if k then return true end
    end
    return false
end
local profCache, profAt = nil, -100
function N.Professions(force)
    local now = GetTime()
    if profCache and not force and now - profAt < 5 then return profCache end
    local M, H, saw = false, false, false
    if GetNumSkillLines and GetSkillLineInfo then
        local okc, n = pcall(GetNumSkillLines)
        if okc and type(n) == "number" and n > 0 then
            saw = true
            for i = 1, n do
                local ok, name, isHeader = pcall(GetSkillLineInfo, i)
                if ok and name and not isHeader and not IsSecret(name) then
                    local low = tostring(name):lower()
                    if low == "mining" then M = true elseif low == "herbalism" then H = true end
                end
            end
        end
    end
    if knowsAny(MINE_SPELLS) then M, saw = true, true end
    if knowsAny(HERB_SPELLS) then H, saw = true, true end
    if not saw and not (C_SpellBook and C_SpellBook.IsSpellKnown) and not IsSpellKnown and not IsPlayerSpell then
        profCache = nil
        return nil
    end
    profCache, profAt = { M = M, H = H }, now
    return profCache
end

function N.PlayerPosition()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not Finite(mapID) or mapID <= 0 then return end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos or IsSecret(pos) then return end
    local x, y = pos.x, pos.y
    if not Finite(x) or not Finite(y) or x < 0 or x > 1 or y < 0 or y > 1 then return end
    return mapID, x, y
end

local dimCache = {}
function N.MapSize(mapID)
    local d = dimCache[mapID]
    if d then return d[1], d[2] end
    if C_Map and C_Map.GetMapWorldSize and mapID then
        local w, h = C_Map.GetMapWorldSize(mapID)
        if Finite(w) and w > 0 and Finite(h) and h > 0 then
            dimCache[mapID] = { w, h }
            return w, h
        end
    end
    return 1000, 1000
end

function N.Yards(mapID, x1, y1, x2, y2)
    local w, h = N.MapSize(mapID)
    local dx, dy = (x2 - x1) * w, (y2 - y1) * h
    return math.sqrt(dx * dx + dy * dy)
end

-- compass word for a direction from (x1,y1) to (x2,y2) on a map
local COMPASS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
function N.Compass(mapID, x1, y1, x2, y2)
    local w, h = N.MapSize(mapID)
    local east, north = (x2 - x1) * w, -(y2 - y1) * h
    local deg = math.deg(math.atan2(east, north)) % 360
    return COMPASS[math.floor((deg + 22.5) / 45) % 8 + 1], deg
end

function N.MapName(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name or ("Map " .. tostring(mapID))
end

---------------------------------------------------------------------------
-- The node store
---------------------------------------------------------------------------
local MERGE_YARDS = 12

local function ZoneList(mapID, create)
    local list = N.nodes[mapID]
    if not list and create then list = {} N.nodes[mapID] = list end
    return list
end
N.ZoneList = ZoneList

-- nearest known node of a label within `yards`, or nil
function N.FindNode(mapID, label, x, y, yards)
    local list = ZoneList(mapID)
    if not list then return nil end
    local best, bestD
    for _, n in ipairs(list) do
        if n.l == label then
            local d = N.Yards(mapID, n.x, n.y, x, y)
            if d <= (yards or MERGE_YARDS) and (not bestD or d < bestD) then best, bestD = n, d end
        end
    end
    return best
end

-- Learn a node, or confirm one already known. state: "up" (seen standing), "down" (just gathered)
function N.Learn(mapID, label, x, y, state)
    local now = time()
    local node = N.FindNode(mapID, label, x, y)
    if node then
        local k = math.min(node.n or 1, 6)
        node.x = (node.x * k + x) / (k + 1)
        node.y = (node.y * k + y) / (k + 1)
        node.n = (node.n or 1) + 1
    else
        node = { l = label, x = x, y = y, n = 1 }
        local list = ZoneList(mapID, true)
        list[#list + 1] = node
        N.Fire("nodeAdded", mapID, node)
    end
    node.seen = now
    if state == "down" then node.up, node.upAt, node.miss = false, now, 0
    elseif state == "up" then node.up, node.upAt, node.miss = true, now, 0 end
    N.Fire("nodesChanged")
    return node
end

function N.Forget(mapID, node)
    local list = ZoneList(mapID)
    if not list then return end
    for i, n in ipairs(list) do
        if n == node then table.remove(list, i) break end
    end
    N.Fire("nodesChanged")
end

function N.CountNodes()
    local total, zones = 0, 0
    for _, list in pairs(N.nodes or {}) do
        if #list > 0 then zones = zones + 1 total = total + #list end
    end
    return total, zones
end

-- a node's state for drawing: "up", "down", or "unknown"; down nodes come back after the respawn time
function N.NodeState(node)
    if node.up == false then
        local mins = (N.db and N.db.respawnMinutes) or 5
        if node.upAt and time() - node.upAt > mins * 60 then return "unknown" end
        return "down"
    elseif node.up == true then
        return "up"
    end
    return "unknown"
end

function N.Ago(t)
    local s = math.max(0, time() - (t or 0))
    if s < 90 then return "just now" end
    if s < 3600 then return math.floor(s / 60) .. "m ago" end
    if s < 86400 then return math.floor(s / 3600) .. "h ago" end
    return math.floor(s / 86400) .. "d ago"
end

function N.FormatTime(sec)
    sec = math.max(0, math.floor(sec or 0))
    local h, m = math.floor(sec / 3600), math.floor((sec % 3600) / 60)
    if h > 0 then return ("%dh %02dm"):format(h, m) end
    return ("%dm %02ds"):format(m, sec % 60)
end

function N.FormatMoney(copper)
    copper = math.max(0, math.floor(copper or 0))
    local g, s = math.floor(copper / 10000), math.floor((copper % 10000) / 100)
    if g > 0 then return ("%dg %02ds"):format(g, s) end
    if s > 0 then return ("%ds %02dc"):format(s, copper % 100) end
    return ("%dc"):format(copper)
end

SLASH_FORAGER1 = "/forager"
SLASH_FORAGER2 = "/fg"
SlashCmdList.FORAGER = function(input)
    local cmd, rest = Trim(input):match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "" or cmd == "show" then
        if N.UI then N.UI.Toggle() end
    elseif cmd == "scan" then
        if N.Scan then N.Scan.Report() end
    elseif cmd == "zone" then
        N.ZoneDebug()
    elseif cmd == "import" then
        N.ImportGatherer(false)
    elseif cmd == "prot" then
        -- which of the window's parts the game treats as protected (these cannot be hidden in combat)
        local f = _G.ForagerFrame
        if not f then Print("Open the window first.") return end
        local ip, explicit = f:IsProtected()
        Print(("Window protected: %s (set on it directly: %s)"):format(tostring(ip), tostring(explicit)))
        local found = 0
        local function walk(fr, depth)
            if depth > 6 then return end
            for _, child in ipairs({ fr:GetChildren() }) do
                local p, e = child:IsProtected()
                if p then
                    found = found + 1
                    if found <= 10 then Print(("  protected: %s (%s)%s"):format(child:GetName() or tostring(child), child:GetObjectType(), e and " directly" or " through a protected part")) end
                end
                walk(child, depth + 1)
            end
        end
        walk(f, 1)
        if found == 0 then Print("None of its parts are protected.") end
        Print("In combat: " .. tostring(InCombatLockdown and InCombatLockdown() or false))
    elseif cmd == "minimap" then
        N.db.minimap.show = not N.db.minimap.show
        Print("Minimap button " .. (N.db.minimap.show and "shown." or "hidden."))
        if N.UI and N.UI.UpdateMinimap then N.UI.UpdateMinimap() end
    elseif cmd == "debug" then
        local v = rest:lower()
        if v == "on" then N.db.debug = true elseif v == "off" then N.db.debug = false else N.db.debug = not N.db.debug end
        Print("Debug " .. (N.db.debug and "on." or "off."))
    else
        Print("/forager - open the window")
        Print("/forager scan - what the minimap scan is doing and why")
        Print("/forager minimap - show or hide the minimap button")
        Print("/forager debug [on|off]")
    end
end
