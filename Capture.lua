-- Capture: notices when you mine or pick a herb, learns the node from where you stood, and keeps the
-- session log (what you gathered, how long it took, what it is worth to a vendor).
local ADDON_NAME, N = ...

local SPELLS = {
    [2575] = "M", [2576] = "M", [3564] = "M", [10248] = "M", [29354] = "M",
    [2366] = "H", [2368] = "H", [3570] = "H", [11993] = "H", [28695] = "H",
}
local NAMES = { ["mining"] = "M", ["herb gathering"] = "H", ["herbalism"] = "H" }
local IDLE_END = 20 * 60    -- a session ends after this long without a gather

local Session = {}
N.Session = Session

local function spellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function profFor(spellID)
    if N.IsSecret(spellID) or type(spellID) ~= "number" then return nil end
    if SPELLS[spellID] then return SPELLS[spellID] end
    local n = spellName(spellID)
    if type(n) == "string" and not N.IsSecret(n) then return NAMES[n:lower()] end
end

---------------------------------------------------------------------------
-- Sessions
---------------------------------------------------------------------------
function Session.Current() return N.db and N.db.current end

function Session.Value(s)
    local total = 0
    for item, qty in pairs(s.items or {}) do total = total + N.SellPrice(item) * qty end
    return total
end

function Session.Count(s)
    local ore, herb = 0, 0
    for item, qty in pairs(s.items or {}) do
        local m = N.BY_ITEM[item]
        if m then if m.prof == "M" then ore = ore + qty else herb = herb + qty end end
    end
    return ore, herb
end

function Session.Start()
    N.db.current = { start = time(), last = time(), items = {}, nodes = {}, gathers = 0, zone = nil }
    N.Fire("session")
    return N.db.current
end

function Session.End()
    local s = N.db.current
    if not s then return end
    N.db.current = nil
    if (s.gathers or 0) > 0 then
        s.stop = s.last or time()
        table.insert(N.db.sessions, 1, s)
        while #N.db.sessions > (N.db.keepSessions or 20) do table.remove(N.db.sessions) end
    end
    N.Fire("session")
end

function Session.Tick()
    local s = N.db and N.db.current
    if s and time() - (s.last or s.start) > IDLE_END then Session.End() end
end

local function record(items, label, mapID)
    local s = N.db.current
    if not s then s = Session.Start() end
    s.last = time()
    s.gathers = (s.gathers or 0) + 1
    s.zone = s.zone or N.MapName(mapID)
    if label then s.nodes[label] = (s.nodes[label] or 0) + 1 end
    for _, it in ipairs(items) do s.items[it.item] = (s.items[it.item] or 0) + it.qty end
    N.Fire("session")
end

---------------------------------------------------------------------------
-- The gather itself
---------------------------------------------------------------------------
local pending
local function now() return GetTime and GetTime() or 0 end

local function onSpell(_, unit, a, b)
    if N.IsSecret(unit) or unit ~= "player" then return end
    local spellID = type(b) == "number" and b or a
    local prof = profFor(spellID)
    if not prof then return end
    local mapID, x, y = N.PlayerPosition()
    pending = { prof = prof, mapID = mapID, x = x, y = y, at = now() }
end
N.AddHook("loaded", function()
    N.On("UNIT_SPELLCAST_SUCCEEDED", onSpell)
end)

local function readLoot()
    local items, bad = {}, false
    for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        if not LootSlotHasItem or LootSlotHasItem(slot) then
            local link = GetLootSlotLink and GetLootSlotLink(slot)
            local _, _, qty = GetLootSlotInfo(slot)
            local id = type(link) == "string" and not N.IsSecret(link) and tonumber(link:match("item:(%d+)"))
            if id and type(qty) == "number" and not N.IsSecret(qty) and qty > 0 then
                if GetLootSourceInfo then
                    local src = { pcall(GetLootSourceInfo, slot) }
                    if src[1] then
                        for i = 2, #src, 2 do
                            local g = src[i]
                            if type(g) == "string" and not N.IsSecret(g) and not g:match("^GameObject%-") then bad = true end
                        end
                    end
                end
                items[#items + 1] = { item = id, qty = qty }
            end
        end
    end
    if bad then return nil end
    return items
end

local function onLoot()
    local p = pending
    if not p then return end
    if now() - p.at > 8 then pending = nil return end
    local items = readLoot()
    if not items or #items == 0 then return end
    pending = nil
    -- the main material in the loot names the node
    local label
    for _, it in ipairs(items) do
        local m = N.BY_ITEM[it.item]
        if m and m.prof == p.prof then label = m.label break end
    end
    if label and p.mapID and p.x then
        local mapID, x, y = N.PlayerPosition()
        -- the node is where you stood when you started; skip it if you were swept far away
        if not mapID or mapID ~= p.mapID or N.Yards(mapID, p.x, p.y, x, y) <= 25 then
            N.Learn(p.mapID, label, p.x, p.y, "down")
        end
    end
    record(items, label, p.mapID or 0)
end
N.AddHook("loaded", function() N.On("LOOT_OPENED", onLoot) end)

N.AddHook("loaded", function()
    local t = 0
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function(_, dt)
        t = t + dt
        if t > 30 then t = 0 Session.Tick() end
    end)
    Session.Tick()
end)
