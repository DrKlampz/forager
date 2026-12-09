-- Zones: what is usually found in each zone, for the info box on the world map. This is a general guide;
-- the "Learned here" line comes from your own journal and is always what you actually found.
local ADDON_NAME, N = ...

-- level range, herbs, ores. Names as the game gives them for the zone.
local Z = {
    ["Elwynn Forest"] = { 1, 10, "Peacebloom, Silverleaf, Earthroot", "Copper, Tin" },
    ["Dun Morogh"] = { 1, 10, "Peacebloom, Silverleaf, Earthroot", "Copper, Tin" },
    ["Tirisfal Glades"] = { 1, 10, "Peacebloom, Silverleaf, Earthroot", "Copper, Tin" },
    ["Durotar"] = { 1, 10, "Peacebloom, Silverleaf, Earthroot", "Copper, Tin" },
    ["Mulgore"] = { 1, 10, "Peacebloom, Silverleaf, Earthroot, Mageroyal", "Copper, Tin" },
    ["Teldrassil"] = { 1, 10, "Peacebloom, Silverleaf, Earthroot", "Copper" },
    ["Westfall"] = { 10, 20, "Peacebloom, Silverleaf, Earthroot, Mageroyal, Briarthorn, Stranglekelp", "Copper, Tin" },
    ["Loch Modan"] = { 10, 20, "Silverleaf, Earthroot, Mageroyal, Briarthorn", "Copper, Tin, Silver" },
    ["Silverpine Forest"] = { 10, 20, "Silverleaf, Earthroot, Mageroyal, Briarthorn", "Copper, Tin, Silver" },
    ["Darkshore"] = { 10, 20, "Silverleaf, Earthroot, Mageroyal, Briarthorn, Stranglekelp", "Copper, Tin, Silver" },
    ["The Barrens"] = { 10, 25, "Earthroot, Mageroyal, Briarthorn, Bruiseweed, Wild Steelbloom, Kingsblood", "Copper, Tin, Silver" },
    ["Redridge Mountains"] = { 15, 25, "Earthroot, Mageroyal, Briarthorn, Bruiseweed, Stranglekelp", "Copper, Tin, Silver" },
    ["Stonetalon Mountains"] = { 15, 27, "Briarthorn, Bruiseweed, Wild Steelbloom, Kingsblood", "Copper, Tin, Silver, Iron" },
    ["Ashenvale"] = { 18, 30, "Briarthorn, Bruiseweed, Wild Steelbloom, Kingsblood, Liferoot, Stranglekelp", "Tin, Silver, Iron" },
    ["Duskwood"] = { 18, 30, "Mageroyal, Briarthorn, Bruiseweed, Liferoot, Stranglekelp", "Tin, Silver" },
    ["Hillsbrad Foothills"] = { 20, 30, "Briarthorn, Bruiseweed, Wild Steelbloom, Kingsblood, Liferoot, Stranglekelp", "Tin, Silver, Iron" },
    ["Wetlands"] = { 20, 30, "Briarthorn, Bruiseweed, Stranglekelp, Kingsblood", "Tin, Silver, Iron" },
    ["Alterac Mountains"] = { 30, 40, "Wild Steelbloom, Kingsblood, Liferoot, Fadeleaf, Icecap", "Iron, Gold, Mithril, Truesilver" },
    ["Arathi Highlands"] = { 30, 40, "Wild Steelbloom, Kingsblood, Liferoot, Fadeleaf, Khadgar's Whisker, Goldthorn, Stranglekelp", "Iron, Gold, Silver, Mithril, Truesilver" },
    ["Desolace"] = { 30, 40, "Kingsblood, Liferoot, Fadeleaf, Khadgar's Whisker, Stranglekelp", "Tin, Iron, Gold, Mithril, Truesilver" },
    ["Stranglethorn Vale"] = { 30, 45, "Bruiseweed, Wild Steelbloom, Kingsblood, Liferoot, Fadeleaf, Khadgar's Whisker, Goldthorn, Stranglekelp", "Tin, Silver, Iron, Gold, Mithril" },
    ["Swamp of Sorrows"] = { 35, 45, "Liferoot, Fadeleaf, Khadgar's Whisker, Goldthorn, Grave Moss", "Iron, Gold, Mithril" },
    ["Badlands"] = { 35, 45, "Khadgar's Whisker, Grave Moss, Goldthorn", "Iron, Gold, Mithril, Truesilver" },
    ["Dustwallow Marsh"] = { 35, 45, "Kingsblood, Liferoot, Fadeleaf, Khadgar's Whisker, Goldthorn, Grave Moss", "Iron, Gold, Mithril" },
    ["Thousand Needles"] = { 40, 50, "Fadeleaf, Khadgar's Whisker, Goldthorn, Grave Moss", "Iron, Gold, Mithril, Truesilver" },
    ["Tanaris"] = { 40, 50, "Fadeleaf, Khadgar's Whisker, Goldthorn, Sungrass", "Iron, Gold, Mithril, Truesilver" },
    ["Feralas"] = { 40, 50, "Sungrass, Goldthorn, Grave Moss, Arthas' Tears, Ghost Mushroom, Purple Lotus", "Iron, Gold, Mithril, Truesilver" },
    ["The Hinterlands"] = { 40, 50, "Sungrass, Goldthorn, Grave Moss, Arthas' Tears, Blindweed, Khadgar's Whisker", "Gold, Mithril, Truesilver" },
    ["Searing Gorge"] = { 43, 50, "Firebloom, Wild Steelbloom", "Iron, Gold, Mithril, Truesilver" },
    ["Azshara"] = { 45, 55, "Sungrass, Purple Lotus, Blindweed, Gromsblood", "Gold, Mithril, Truesilver" },
    ["Blasted Lands"] = { 45, 55, "Firebloom, Gromsblood", "Iron, Gold, Mithril, Truesilver" },
    ["Un'Goro Crater"] = { 48, 55, "Sungrass, Gromsblood, Blindweed, Purple Lotus", "Gold, Mithril, Thorium" },
    ["Felwood"] = { 48, 55, "Dreamfoil, Golden Sansam, Mountain Silversage, Plaguebloom, Gromsblood, Sungrass", "Mithril, Thorium" },
    ["Burning Steppes"] = { 50, 58, "Firebloom, Gromsblood, Dreamfoil", "Mithril, Thorium, Truesilver" },
    ["Western Plaguelands"] = { 51, 58, "Arthas' Tears, Sungrass, Plaguebloom, Purple Lotus", "Gold, Mithril, Truesilver" },
    ["Eastern Plaguelands"] = { 53, 60, "Plaguebloom, Arthas' Tears, Sungrass, Gromsblood", "Mithril, Thorium, Truesilver" },
    ["Winterspring"] = { 53, 60, "Icecap, Mountain Silversage, Plaguebloom, Golden Sansam, Dreamfoil", "Mithril, Thorium, Truesilver" },
    ["Silithus"] = { 55, 60, "Dreamfoil, Mountain Silversage, Sungrass, Golden Sansam", "Mithril, Thorium" },
}
N.ZONE_GUIDE = Z

-- skinning leather by zone level (the game's own tiers)
local LEATHER = {
    { 1, 20, "Ruined Leather Scraps, Light Leather" },
    { 15, 30, "Medium Leather" },
    { 25, 40, "Heavy Leather" },
    { 35, 50, "Thick Leather" },
    { 45, 60, "Rugged Leather" },
}
function N.LeatherFor(lo, hi)
    local out = {}
    for _, t in ipairs(LEATHER) do
        if lo <= t[2] and hi >= t[1] then out[#out + 1] = t[3] end
    end
    return table.concat(out, ", ")
end

-- what your journal holds for a zone: "14 Copper, 9 Tin"
function N.LearnedHere(mapID)
    local list = N.ZoneList(mapID)
    if not list or #list == 0 then return nil end
    local counts = {}
    for _, n in ipairs(list) do counts[n.l] = (counts[n.l] or 0) + 1 end
    local parts = {}
    for _, m in ipairs(N.MATERIALS) do
        if counts[m.label] then parts[#parts + 1] = counts[m.label] .. " " .. m.label end
    end
    return table.concat(parts, ", "), #list
end

---------------------------------------------------------------------------
-- The info box on the world map: the zone under the cursor
---------------------------------------------------------------------------
local box
local function build()
    if box or not WorldMapFrame then return box end
    box = CreateFrame("Frame", "ForagerZoneInfo", WorldMapFrame, "BackdropTemplate")
    box:SetFrameStrata("TOOLTIP")
    box:SetSize(300, 60)
    box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    box:SetBackdropColor(0.06, 0.06, 0.08, 0.9)
    box:SetBackdropBorderColor(0.5, 0.82, 0.43, 0.8)
    box:EnableMouse(false)
    box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    box.title:SetPoint("TOPLEFT", 8, -6)
    box.title:SetJustifyH("LEFT")
    box.body = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.body:SetPoint("TOPLEFT", box.title, "BOTTOMLEFT", 0, -3)
    box.body:SetWidth(284)
    box.body:SetJustifyH("LEFT")
    box.body:SetSpacing(2)
    box:Hide()
    return box
end

-- the zone under the cursor: with OpenMap's stitched map, the zone at that point; with the game's own map, the
-- zone the cursor is over on the map being viewed (or the viewed map itself)
local function zoneUnderCursor()
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then return nil end
    local api = _G.OpenMapAPI
    if api and api.IsStitched and api.IsStitched() then
        local u, v = api.CursorPosition()
        if u then
            local id = api.MapAt(u, v)
            if id then return id end
        end
    end
    local view = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    local sc = WorldMapFrame.ScrollContainer
    if view and sc and sc.GetNormalizedCursorPosition and C_Map and C_Map.GetMapInfoAtPosition then
        local x, y = sc:GetNormalizedCursorPosition()
        if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            local info = C_Map.GetMapInfoAtPosition(view, x, y)
            if info and info.mapID then return info.mapID end
        end
    end
    return view
end

-- the zone to describe: under the cursor, else the map being viewed, else the one you stand in
local function pickZone()
    local ids = { zoneUnderCursor(), WorldMapFrame.GetMapID and WorldMapFrame:GetMapID(), C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") }
    for _, id in ipairs(ids) do
        if id then
            local name = N.MapName(id)
            if Z[name] or N.LearnedHere(id) then return id end
        end
    end
    return ids[1]
end
function N.ZoneDebug()
    local api = _G.OpenMapAPI
    local id = WorldMapFrame and pickZone()
    local name = id and N.MapName(id)
    N.Print(("zone box: %s, OpenMap %s, stitched %s, zone %s (%s), guide %s, setting %s, map shown %s"):format(
        box and "built" or "not built", api and "present" or "absent", tostring(api and api.IsStitched and api.IsStitched()),
        tostring(id), tostring(name), tostring(name and Z[name] ~= nil), tostring(N.db and N.db.zoneInfo), tostring(WorldMapFrame and WorldMapFrame:IsShown())))
end


-- colour-code the comma lists in the zone box, one shade per item
local ITEM_COL = {
    -- herbs by tier (pale green for starter herbs up to violet for the rare ones)
    Peacebloom = "a8e08a", Silverleaf = "a8e08a", Earthroot = "a8e08a", Mageroyal = "8fd870", Briarthorn = "8fd870",
    Stranglekelp = "7fe0a8", Bruiseweed = "6cd060", ["Wild Steelbloom"] = "6cd060", ["Grave Moss"] = "5cc860", Kingsblood = "5cc860",
    Liferoot = "4cc070", Fadeleaf = "4cc070", Goldthorn = "40d890", ["Khadgar's Whisker"] = "40d890", Wintersbite = "50e0c0",
    Firebloom = "ff9a5a", ["Purple Lotus"] = "c090ff", Sungrass = "ffd060", ["Ghost Mushroom"] = "d0e8ff", Gromsblood = "70c850",
    ["Golden Sansam"] = "ffc040", Dreamfoil = "60e0d8", ["Mountain Silversage"] = "c8e0ff", Plaguebloom = "a0d040", Icecap = "80d0ff",
    ["Black Lotus"] = "c060ff", Blindweed = "90e090", ["Arthas' Tears"] = "d8f0d0", Sorrowmoss = "a090d0",
    -- ores by metal
    ["Copper"] = "d98040", Tin = "b8c4d0", Silver = "f0f4ff", Iron = "9a9aa8", Gold = "ffd040", Mithril = "70b8ff", Thorium = "58e0a0",
    ["Truesilver"] = "e0f0ff", ["Dark Iron"] = "c0503c", ["Rich Thorium"] = "40f0b0", ["Small Obsidian"] = "9060c0", ["Large Obsidian"] = "9060c0",
    -- leather by weight
    ["Ruined Leather"] = "b09060", ["Light Leather"] = "d8c090", ["Medium Leather"] = "d0a060", ["Heavy Leather"] = "c08040",
    ["Thick Leather"] = "b06a30", ["Rugged Leather"] = "a05a28",
}
local CYCLE = { "7fd0f0", "9fe0c0", "f0d890", "d0b0f0" }
function N.ColourList(str, default)
    if not str or str == "" then return str end
    local out, i = {}, 0
    for item in (str .. ","):gmatch("%s*(.-)%s*,") do
        if item ~= "" then
            i = i + 1
            local c = ITEM_COL[item] or default or CYCLE[(i - 1) % #CYCLE + 1]
            out[#out + 1] = "|cff" .. c .. item .. "|r"
        end
    end
    return table.concat(out, ", ")
end


-- harvesting difficulty: the skill each herb and ore needs, coloured against your own skill the way the game colours skill-ups
local NEED = {
    Peacebloom = 1, Silverleaf = 1, Earthroot = 15, Mageroyal = 50, Briarthorn = 70, Stranglekelp = 85, Bruiseweed = 100,
    ["Wild Steelbloom"] = 115, ["Grave Moss"] = 120, Kingsblood = 125, Liferoot = 150, Fadeleaf = 160, Goldthorn = 170,
    ["Khadgar's Whisker"] = 185, Wintersbite = 195, Firebloom = 205, ["Purple Lotus"] = 210, ["Arthas' Tears"] = 220,
    Sungrass = 230, Blindweed = 235, ["Ghost Mushroom"] = 245, Gromsblood = 250, ["Golden Sansam"] = 260, Dreamfoil = 270,
    ["Mountain Silversage"] = 280, Plaguebloom = 285, Icecap = 290, ["Black Lotus"] = 300,
    Copper = 1, Tin = 65, Incendicite = 65, Silver = 75, ["Lesser Bloodstone"] = 75, Iron = 125, Indurium = 150, Gold = 155,
    Mithril = 175, Truesilver = 230, ["Dark Iron"] = 230, Thorium = 245,
}
local function mySkill(name)
    -- the older skill list first, then the newer profession calls, since this client may only have one of them
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local n, header, _, rank = GetSkillLineInfo(i)
            if n == name and not header then return rank end
        end
    end
    if GetProfessions and GetProfessionInfo then
        local ok, a, b = pcall(GetProfessions)
        if ok then
            for _, idx in ipairs({ a, b }) do
                if idx then
                    local pn, _, rank = GetProfessionInfo(idx)
                    if pn == name then return rank end
                end
            end
        end
    end
end
local function diffColour(need, have)
    if need > have then return "ff4040" end      -- red: you cannot take it yet
    local over = have - need
    if over < 25 then return "ff8000" end        -- orange: a skill-up every time
    if over < 50 then return "ffe020" end        -- yellow: a good chance
    if over < 75 then return "50d050" end        -- green: a small chance
    return "9a9a9a"                              -- grey: too easy to teach you anything
end
-- with no skill to compare against, colour by how deep into the skill range the node sits (green = early, red = late)
local function rangeColour(need)
    if need < 75 then return "50d050" elseif need < 150 then return "c8e030" elseif need < 225 then return "ffa020" end
    return "ff5040"
end
-- colours a comma list of herbs or ores by how hard they are; returns the text and whether your own skill was found
function N.DifficultyList(str, skillName, neutral)
    local have = mySkill(skillName)
    if not str or str == "" then return str, have ~= nil end
    local out = {}
    for item in (str .. ","):gmatch("%s*(.-)%s*,") do
        if item ~= "" then
            local need = NEED[item]
            local c = neutral
            if need then c = have and diffColour(need, have) or rangeColour(need) end
            out[#out + 1] = "|cff" .. c .. item .. "|r" .. ((need and need > 1) and (" |cff9a9aa0" .. need .. "|r") or "")
        end
    end
    return table.concat(out, ", "), have ~= nil
end

local function refresh()
    if not N.db or not N.db.zoneInfo then if box then box:Hide() end return end
    build()
    if not box then return end
    local mapID = pickZone()
    local name = mapID and N.MapName(mapID)
    local guide = name and Z[name]
    local learned, count = nil, nil
    if mapID then learned, count = N.LearnedHere(mapID) end
    if not guide and not learned then box:Hide() return end
    box.title:SetText(guide and ("%s  |cff9a9aa0(level %d-%d)|r"):format(name, guide[1], guide[2]) or name)
    local lines = {}
    if guide then
        local herbs, hKnown = N.DifficultyList(guide[3], "Herbalism", "6cc060")
        local ores, mKnown = N.DifficultyList(guide[4], "Mining", "b4b4c0")
        lines[#lines + 1] = "|cff6cc060Herbs:|r " .. herbs
        lines[#lines + 1] = "|cffb4b4c0Ores:|r " .. ores
        lines[#lines + 1] = "|cffd0a060Leather:|r " .. N.ColourList(N.LeatherFor(guide[1], guide[2]), "d0a060")
        if hKnown or mKnown then
            lines[#lines + 1] = "|cff9a9aa0Skill needed after each name. Against your skill: |cffff4040too hard|r |cffff8000orange|r |cffffe020yellow|r |cff50d050green|r |cff9a9aa0grey = too easy|r"
        else
            lines[#lines + 1] = "|cff9a9aa0Skill needed after each name. No Herbalism or Mining found, so: |cff50d050early|r |cffc8e030mid|r |cffffa020late|r |cffff5040end game|r"
        end
    end
    if learned then lines[#lines + 1] = ("|cffffd140Learned here (%d):|r %s"):format(count, learned) end
    box.body:SetText(table.concat(lines, "\n"))
    box:SetHeight(box.title:GetStringHeight() + box.body:GetStringHeight() + 18)
    box:ClearAllPoints()
    box:SetPoint("BOTTOMLEFT", WorldMapFrame, "BOTTOMLEFT", 14, 14)
    box:Show()
end

N.AddHook("loaded", function()
    local t = 0
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function(_, dt)
        t = t + dt
        if t < 0.15 then return end
        t = 0
        if WorldMapFrame and WorldMapFrame:IsShown() then refresh() elseif box then box:Hide() end
    end)
end)

-- ===== button on the WORLD MAP (not the minimap): click = pins on/off, right-click = guide box on/off =====
do
    local btn
    local function redraw()
        N.Fire("nodesChanged")
        if N.Pins and N.Pins.UpdateTracker then N.Pins.UpdateTracker() end
    end
    local function paint()
        if not btn then return end
        local pins, box = N.db.worldMap, N.db.zoneInfo
        btn.icon:SetDesaturated(not pins)
        btn.icon:SetAlpha(pins and 1 or 0.55)
        btn.cross:SetShown(not pins)
        btn.dot:SetShown(box and true or false)
    end
    local function build()
        if btn or not WorldMapFrame then return end
        local host = WorldMapFrame.ScrollContainer or WorldMapFrame
        btn = CreateFrame("Button", "ForagerMapToggle", WorldMapFrame)
        btn:SetSize(26, 26)
        btn:SetFrameStrata("TOOLTIP")
        btn:SetFrameLevel(200)
        WorldMapFrame.davidMapBtns = (WorldMapFrame.davidMapBtns or 0) + 1
        btn:SetPoint("TOPRIGHT", host, "TOPRIGHT", -10 - (WorldMapFrame.davidMapBtns - 1) * 30, -10)
        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        btn.bg:SetAllPoints()
        btn.bg:SetColorTexture(0, 0, 0, 0.6)
        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetPoint("TOPLEFT", 2, -2)
        btn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        btn.icon:SetTexture("Interface\\Icons\\INV_Ore_Copper_01")
        btn.cross = btn:CreateTexture(nil, "OVERLAY")
        btn.cross:SetAllPoints()
        btn.cross:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
        btn.dot = btn:CreateTexture(nil, "OVERLAY")
        btn.dot:SetSize(6, 6)
        btn.dot:SetPoint("BOTTOMRIGHT", -1, 1)
        btn.dot:SetColorTexture(0.4, 1, 0.4, 1)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:SetScript("OnClick", function(_, which)
            if which == "RightButton" then N.db.zoneInfo = not N.db.zoneInfo
            else N.db.worldMap = not N.db.worldMap end
            paint()
            pcall(redraw)
        end)
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
            GameTooltip:AddLine("Forager")
            GameTooltip:AddLine("Click: show or hide gathering nodes on this map (" .. (N.db.worldMap and "|cff55ff55shown|r" or "|cffff6060hidden|r") .. ")", 1, 1, 1)
            GameTooltip:AddLine("Right-click: show or hide the zone guide box (bottom left) (" .. (N.db.zoneInfo and "|cff55ff55shown|r" or "|cffff6060hidden|r") .. ")", 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        paint()
    end
    local tt = 0
    local drv = CreateFrame("Frame")
    drv:SetScript("OnUpdate", function(_, dt)
        tt = tt + dt
        if tt < 0.5 then return end
        tt = 0
        if not N.db then return end
        if not btn and WorldMapFrame then pcall(build) end
        if btn then paint() end
    end)
end
