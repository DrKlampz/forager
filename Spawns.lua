-- Spawns: herb and ore spawn points from ForeverDB.net (Spawns_Data.lua), shown beside the nodes you learned yourself.
-- "seen" points were recorded by players in WoW Forever; "classic" points are Classic spawns that may differ in Forever.
-- A spawn point you already learned yourself is not drawn twice.
local ADDON_NAME, N = ...

local S = {}
N.Spawns = S
local floor = math.floor
local DEDUP = 0.006   -- how close (share of the map) a learned node must be to stand in for a spawn point

local function labelFor(kind)
    local m = N.BY_ITEM[kind.item]
    return (m and m.label) or kind.n
end

local decoded = {}   -- mapID -> list of { l, x, y, spawn = "seen"|"classic", prof }
local merged = {}    -- mapID -> list for the pins (learned + spawns), rebuilt when nodes change

local function decode(str, out, label, src, prof)
    for i = 1, #str - 3, 4 do
        local x, y = tonumber(str:sub(i, i + 1), 36), tonumber(str:sub(i + 2, i + 3), 36)
        if x and y then out[#out + 1] = { l = label, x = x / 1000, y = y / 1000, spawn = src, prof = prof } end
    end
end

function S.Zone(mapID)
    local d = N.SPAWNS
    if not (d and N.db and N.db.spawns) then return nil end
    local list = decoded[mapID]
    if list then return list end
    local z = d.zones[mapID]
    if not z then return nil end
    list = {}
    local at = {}
    for id, e in pairs(z) do
        local kind = d.kinds[id]
        if kind then
            local label = labelFor(kind)
            local prof = kind.p == "mine" and "M" or "H"
            local before = #list
            if e.f and e.f ~= "" then decode(e.f, list, label, "seen", prof) end
            if e.c and e.c ~= "" then decode(e.c, list, label, "classic", prof) end
        end
    end
    -- the same spot listed by Forever and Classic: keep the seen one
    local keep, seen = {}, {}
    table.sort(list, function(a, b) if a.spawn ~= b.spawn then return a.spawn == "seen" end return false end)
    for _, n in ipairs(list) do
        local key = n.l .. ":" .. floor(n.x * 250) .. ":" .. floor(n.y * 250)
        if not seen[key] then seen[key] = true keep[#keep + 1] = n end
    end
    decoded[mapID] = keep
    return keep
end

-- how many spawn points Forager carries per material label, and the zone you are standing in (for the Nodes list)
local totals
function S.Totals(mapID)
    if not (N.SPAWNS and N.db and N.db.spawns) then return {}, {} end
    if not totals then
        totals = {}
        for m in pairs(N.SPAWNS.zones) do
            for _, n in ipairs(S.Zone(m) or {}) do totals[n.l] = (totals[n.l] or 0) + 1 end
        end
    end
    local here = {}
    for _, n in ipairs(mapID and S.Zone(mapID) or {}) do here[n.l] = (here[n.l] or 0) + 1 end
    return totals, here
end

-- everything to draw for a zone: your nodes, then the spawn points they don't already cover
function S.PinList(mapID)
    local cached = merged[mapID]
    if cached then return cached end
    local out = {}
    local mine = N.ZoneList(mapID)
    if mine then for _, n in ipairs(mine) do out[#out + 1] = n end end
    local sp = S.Zone(mapID)
    if sp then
        local byLabel = {}
        for _, n in ipairs(mine or {}) do
            local t = byLabel[n.l]
            if not t then t = {} byLabel[n.l] = t end
            t[#t + 1] = n
        end
        for _, s in ipairs(sp) do
            local covered = false
            for _, n in ipairs(byLabel[s.l] or {}) do
                if math.abs(n.x - s.x) < DEDUP and math.abs(n.y - s.y) < DEDUP then covered = true break end
            end
            if not covered then out[#out + 1] = s end
        end
    end
    merged[mapID] = out
    return out
end

-- zones that have any spawn data, for the stitched world map
function S.Zones()
    local out = {}
    if N.SPAWNS and N.db and N.db.spawns then for m in pairs(N.SPAWNS.zones) do out[#out + 1] = m end end
    return out
end

N.AddHook("nodesChanged", function() wipe(merged) end)
N.AddHook("loaded", function() wipe(merged) end)
