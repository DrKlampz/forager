-- Pins: node icons on the world map and the minimap, the route to the next node, and the small tracker box.
local ADDON_NAME, N = ...
local Pins = {}
N.Pins = Pins
local Scan = N.Scan
local floor = math.floor

local MINI_RANGE = 0.96          -- share of the minimap radius where pins still show
local pool = { world = {}, mini = {} }
local used = { world = 0, mini = 0 }
local worldOverlay, miniOverlay
local lines, usedLines = {}, 0
local nextNode

local function createPin(parent, kind)
    local pin = CreateFrame("Button", nil, parent)
    pin:SetFrameStrata(kind == "world" and "HIGH" or "MEDIUM")
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints()
    pin.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    pin.ring = pin:CreateTexture(nil, "OVERLAY")
    pin.ring:SetPoint("TOPLEFT", -2, 2)
    pin.ring:SetPoint("BOTTOMRIGHT", 2, -2)
    pin.ring:SetColorTexture(0, 0, 0, 1)
    pin.ring:SetDrawLayer("BACKGROUND")
    pin.next = pin:CreateTexture(nil, "OVERLAY")
    pin.next:SetPoint("TOPLEFT", -5, 5)
    pin.next:SetPoint("BOTTOMRIGHT", 5, -5)
    pin.next:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    pin.next:SetBlendMode("ADD")
    pin.next:Hide()
    pin:SetScript("OnEnter", function(self)
        if not self.node then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local m = N.BY_LABEL[self.node.l]
        GameTooltip:AddLine(self.node.l, 0.5, 0.9, 0.4)
        if self.node.spawn then
            GameTooltip:AddLine(self.node.spawn == "seen" and "|cff40ff40Seen by players in WoW Forever|r" or "|cffd0d060Classic spawn point (may differ in Forever)|r", 0.9, 0.9, 0.9)
            GameTooltip:Show()
            return
        end
        local state = N.NodeState(self.node)
        local word = state == "up" and "|cff40ff40seen standing|r" or state == "down" and "|cffff9040gathered or missing lately|r" or "not checked lately"
        GameTooltip:AddLine(word, 0.9, 0.9, 0.9)
        if self.node.seen then GameTooltip:AddLine("Last seen " .. N.Ago(self.node.seen), 0.6, 0.6, 0.6) end
        GameTooltip:AddLine("Right-click: forget this node", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin:RegisterForClicks("RightButtonUp")
    pin:SetScript("OnClick", function(self)
        if self.node and self.mapID and not self.node.spawn then
            N.Forget(self.mapID, self.node)
            GameTooltip:Hide()
        end
    end)
    return pin
end

local function acquire(kind, parent)
    used[kind] = used[kind] + 1
    local pin = pool[kind][used[kind]]
    if not pin then
        pin = createPin(parent, kind)
        pool[kind][used[kind]] = pin
    end
    return pin
end

local function release(kind)
    for i = used[kind] + 1, #pool[kind] do pool[kind][i]:Hide() end
end

-- size a pin and keep its ring and highlight in proportion (fixed offsets would balloon when the canvas is zoomed in)
local function setPinSize(pin, size)
    pin:SetSize(size, size)
    local r, n = size * 0.1, size * 0.3
    pin.ring:ClearAllPoints()
    pin.ring:SetPoint("TOPLEFT", -r, r)
    pin.ring:SetPoint("BOTTOMRIGHT", r, -r)
    pin.next:ClearAllPoints()
    pin.next:SetPoint("TOPLEFT", -n, n)
    pin.next:SetPoint("BOTTOMRIGHT", n, -n)
end
Pins.SetPinSize = setPinSize

local function style(pin, node, size)
    local m = N.BY_LABEL[node.l]
    pin.node = node
    setPinSize(pin, size)
    pin.icon:SetTexture(m and N.ItemIcon(m.item) or 134400)
    local state = N.NodeState(node)
    local alpha = N.db.pinAlpha or 1
    if state == "down" and N.db.fadeDown then
        alpha = alpha * 0.35
        pin.icon:SetDesaturated(true)
    else
        pin.icon:SetDesaturated(false)
    end
    if node.spawn == "classic" then alpha = alpha * 0.6 end
    pin:SetAlpha(alpha)
    pin.next:SetShown(nextNode == node)
    local c = m and m.prof == "M" and { 0.75, 0.75, 0.8 } or { 0.45, 0.85, 0.35 }
    pin.ring:SetColorTexture(c[1], c[2], c[3], 1)
end

-- A real node already sitting on a pin (a dot from Find Minerals or Find Herbs, found by the minimap scan) makes the pin
-- pointless, so it is hidden while that node is there. Rebuilt after every sweep; true when the set changed.
local function coverYards() return tonumber(N.db.coverYards) or 15 end
local covered = {}
function Pins.UpdateCovered()
    local new, changed = {}, false
    local mapID = Scan.mapID
    if Scan.ready and not Scan.blind and mapID and Scan.IsEnabled() and #Scan.dots > 0 then
        local list = N.Spawns.PinList(mapID)
        for _, n in ipairs(list or {}) do
            for _, d in ipairs(Scan.dots) do
                if math.abs(d.x - n.x) < 0.05 and math.abs(d.y - n.y) < 0.05 and N.Yards(mapID, d.x, d.y, n.x, n.y) <= coverYards() then
                    new[n] = true
                    break
                end
            end
        end
    end
    for n in pairs(new) do if not covered[n] then changed = true end end
    for n in pairs(covered) do if not new[n] then changed = true end end
    covered = new
    return changed
end

-- a node shows when it isn't hidden and you have the profession for it; with neither profession nothing shows
local function visible(node)
    if N.db.hidden[node.l] then return false end
    if N.db.needProf then
        local have = N.Professions()
        if have then
            local m = N.BY_LABEL[node.l]
            local prof = node.prof or (m and m.prof)
            if prof == "M" then return have.M end
            if prof == "H" then return have.H end
            return have.M or have.H
        end
    end
    return true
end

---------------------------------------------------------------------------
-- Route: nearest-neighbour from where you stand through nodes believed up
---------------------------------------------------------------------------
local route = {}
local function wanted(node)
    return visible(node) and N.NodeState(node) ~= "down"
end

function Pins.BuildRoute(mapID, px, py)
    wipe(route)
    local list = N.Spawns.PinList(mapID)
    if not list then return route end
    local left = {}
    for _, n in ipairs(list) do if wanted(n) then left[#left + 1] = n end end
    local cx, cy = px, py
    for _ = 1, 12 do
        local best, bi, bd
        for i, n in ipairs(left) do
            local d = N.Yards(mapID, cx, cy, n.x, n.y)
            if not bd or d < bd then best, bi, bd = n, i, d end
        end
        if not best then break end
        route[#route + 1] = best
        table.remove(left, bi)
        cx, cy = best.x, best.y
    end
    return route
end
Pins.route = route

local function acquireLine(parent)
    usedLines = usedLines + 1
    local l = lines[usedLines]
    if not l then
        l = parent:CreateLine(nil, "OVERLAY")
        l:SetThickness(2)
        l:SetColorTexture(1, 0.85, 0.2, 0.7)
        lines[usedLines] = l
    end
    l:Show()
    return l
end

---------------------------------------------------------------------------
-- World map
---------------------------------------------------------------------------
local function canvas()
    if not WorldMapFrame or not WorldMapFrame.ScrollContainer then return nil end
    return WorldMapFrame.ScrollContainer.Child or WorldMapFrame.ScrollContainer
end

local function ensureWorld()
    local c = canvas()
    if not c then return end
    if worldOverlay and worldOverlay:GetParent() == c then return end
    if not worldOverlay then worldOverlay = CreateFrame("Frame", nil, c) else worldOverlay:SetParent(c) worldOverlay:ClearAllPoints() end
    worldOverlay:SetAllPoints(c)
    worldOverlay:SetFrameLevel(c:GetFrameLevel() + 50)
    worldOverlay:SetFrameStrata("HIGH")
end

-- where a node sits on the canvas, 0..1. With OpenMap's stitched map every zone is part of one canvas, so a
-- zone's own coordinates are converted through OpenMap; with the game's own map only the viewed zone has pins.
local function stitched()
    local api = _G.OpenMapAPI
    return api and api.IsStitched and api.IsStitched() and api.WorldFromMap and api.MapFromWorld and api or nil
end

local function toCanvas(api, host, mapID, x, y)
    local u, v = api.WorldFromMap(mapID, x, y)
    if not u then return nil end
    local cx, cy = api.MapFromWorld(host, u, v)
    return cx, cy
end

function Pins.RefreshWorld()
    ensureWorld()
    usedLines = 0
    used.world = 0
    if worldOverlay and WorldMapFrame and WorldMapFrame:IsShown() and N.db.worldMap then
        local view = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
        local c = canvas()
        local w, h = c:GetWidth(), c:GetHeight()
        -- pins are children of the canvas, so they are scaled with it: size them against what is really on screen
        local scale = worldOverlay:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if not scale or scale <= 0 then scale = 1 end
        local size = (N.db.pinSize or 14) / math.max(scale, 0.05)
        local api = stitched()
        -- nothing moved since the last draw: leave the pins as they are
        local sig = table.concat({ tostring(N.db.needProf), tostring(N.db.pinsFar), tostring(view), floor(w), Pins.zoomGen or 0, tostring(api ~= nil), Pins.rev or 0, N.db.maxSpawn or 0, tostring(N.db.showClassic), tostring(N.db.spawns), N.db.pinSize or 0 }, ":")
        local same = sig == Pins.lastSig
        if w and w > 0 and view then
            local zones = {}
            if api then
                local have = {}
                for mapID in pairs(N.nodes or {}) do have[mapID] = true end
                for _, mapID in ipairs(N.Spawns.Zones()) do have[mapID] = true end
                for mapID in pairs(have) do zones[#zones + 1] = mapID end
            else
                zones[1] = view
            end
            -- pins, in three passes (your nodes, then spawn points players saw in Forever, then Classic ones); a spawn
            -- point is skipped when another pin already sits in its patch of the map, so a zoomed-out map stays readable
            -- zoomed out to a continent or the world, the spawn points thin out further and the pins shrink
            -- "far" = how much ground the window shows. With OpenMap the map underneath can stay a continent while you are
            -- zoomed right in, so the width on screen in yards decides; with the game's own map the kind of map does.
            local far
            do
                local sc0 = WorldMapFrame.ScrollContainer
                local vw0, vh0 = sc0:GetWidth(), nil
                local hostW = N.MapSize(view)
                if api and vw0 and hostW and w > 0 then
                    local cs0, ss0 = c:GetEffectiveScale(), sc0:GetEffectiveScale()
                    local canvasUnits = vw0 * ss0 / cs0
                    far = (canvasUnits / w) * hostW > 14000
                else
                    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(view)
                    far = info and info.mapType and info.mapType <= 2
                end
            end
            Pins.sizeFactor = far and 0.75 or 1
            if far then size = size * 0.75 end
            local taken, placed, spawnPins, MAXSPAWN = {}, 0, 0, far and math.floor((N.db.maxSpawn or 350) / 3) or (N.db.maxSpawn or 350)
            if same then used.world = Pins.lastUsed or 0 end
            local cell = size * (far and 3.2 or 1.15)
            -- only what is inside the part of the canvas you can see (so the cap is spent on what you look at)
            local sc = WorldMapFrame.ScrollContainer
            local cs, ss = c:GetEffectiveScale(), sc:GetEffectiveScale()
            local cl, ct = c:GetLeft(), c:GetTop()
            local vl, vr, vt, vb = sc:GetLeft(), sc:GetRight(), sc:GetTop(), sc:GetBottom()
            local function inView(nx, ny)
                if not (cl and vl and cs and ss) then return true end
                local sx = (cl + nx * w) * cs
                local sy = (ct - ny * h) * cs
                local pad = 24
                return sx >= vl * ss - pad and sx <= vr * ss + pad and sy <= vt * ss + pad and sy >= vb * ss - pad
            end
            local function place(mapID, node)
                local nx, ny = node.x, node.y
                if api then
                    if node._h ~= view or node._m ~= mapID then
                        node._h, node._m = view, mapID
                        node._cx, node._cy = toCanvas(api, view, mapID, node.x, node.y)
                    end
                    nx, ny = node._cx, node._cy
                end
                if not nx or not inView(nx, ny) then return end
                if node.spawn == "classic" and N.db.showClassic == false then return end
                if node.spawn and covered[node] then return end
                local gx, gy = floor(nx * w / cell), floor(ny * h / cell)
                local key = gx * 100003 + gy
                if node.spawn then
                    if taken[key] or spawnPins >= MAXSPAWN then return end
                    spawnPins = spawnPins + 1
                end
                taken[key] = true
                local pin = acquire("world", worldOverlay)
                pin:SetParent(worldOverlay)
                style(pin, node, size)
                pin.mapID = mapID
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", worldOverlay, "TOPLEFT", nx * w, -ny * h)
                pin:Show()
            end
            -- zoomed out to a continent or the world the zone box tells you what is where; no icons unless asked for
            local noPins = far and not N.db.pinsFar
            for pass = 1, ((same or noPins) and 0 or 3) do
                for _, mapID in ipairs(zones) do
                    local list = N.Spawns.PinList(mapID)
                    if list then
                        for _, node in ipairs(list) do
                            local p = not node.spawn and 1 or node.spawn == "seen" and 2 or 3
                            if p == pass and visible(node) then place(mapID, node) end
                        end
                    end
                end
            end
            if not same then Pins.lastSig, Pins.lastUsed = sig, used.world end
            -- the route, from the player through the next nodes
            local pm, px, py = N.PlayerPosition()
            if N.db.route and N.db.routeLines and pm and #route > 0 then
                local sx, sy = px, py
                if api then sx, sy = toCanvas(api, view, pm, px, py) elseif pm ~= view then sx = nil end
                if sx then
                    local prevX, prevY = sx * w, -sy * h
                    for _, node in ipairs(route) do
                        local nx, ny = node.x, node.y
                        if api then nx, ny = toCanvas(api, view, pm, node.x, node.y) end
                        if nx then
                            local l = acquireLine(worldOverlay)
                            l:SetStartPoint("TOPLEFT", worldOverlay, prevX, prevY)
                            prevX, prevY = nx * w, -ny * h
                            l:SetEndPoint("TOPLEFT", worldOverlay, prevX, prevY)
                        end
                    end
                end
            end
        end
    end
    release("world")
    for i = usedLines + 1, #lines do lines[i]:Hide() end
end

---------------------------------------------------------------------------
-- Minimap
---------------------------------------------------------------------------
function Pins.RefreshMini()
    used.mini = 0
    if Minimap and N.db.minimapPins then
        if not miniOverlay then
            miniOverlay = CreateFrame("Frame", nil, Minimap)
            miniOverlay:SetAllPoints(Minimap)
            miniOverlay:SetFrameLevel(Minimap:GetFrameLevel() + 10)
        end
        local p = Scan.Projection()
        local list = p and N.Spawns.PinList(p.mapID)
        if list then
            local presence = Scan.ready and Scan.mapID == p.mapID and Scan.IsEnabled() and not Scan.blind
            local reach = p.radius * MINI_RANGE
            local size = N.db.miniPinSize or 14
            for _, node in ipairs(list) do
                if visible(node) and not (node.spawn == "classic" and N.db.showClassic == false) then
                    local ux, uy, dist = Scan.Project(p, node.x, node.y)
                    if dist <= reach then
                        local state = N.NodeState(node)
                        -- the game already draws a dot on a node that is up, so the scan's word is enough
                        if not (presence and (state == "up" or covered[node])) then
                            local pin = acquire("mini", miniOverlay)
                            pin:SetParent(miniOverlay)
                            style(pin, node, size)
                            pin.mapID = p.mapID
                            pin:ClearAllPoints()
                            pin:SetPoint("CENTER", miniOverlay, "CENTER", ux, uy)
                            pin:EnableMouse(false)
                            pin:Show()
                        end
                    end
                end
            end
        end
    end
    release("mini")
end

---------------------------------------------------------------------------
-- The tracker box: next node, how far, which way, and the session so far
---------------------------------------------------------------------------
local box
local function buildBox()
    if box then return box end
    box = CreateFrame("Button", "ForagerTracker", UIParent, "BackdropTemplate")
    box:SetSize(210, 44)
    box:SetFrameStrata("MEDIUM")
    box:SetClampedToScreen(true)
    box:SetMovable(true)
    box:EnableMouse(true)
    box:RegisterForDrag("LeftButton")
    box:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    box:SetBackdropColor(0.06, 0.06, 0.08, 0.85)
    box:SetBackdropBorderColor(0.26, 0.26, 0.31, 1)
    box.icon = box:CreateTexture(nil, "ARTWORK")
    box.icon:SetSize(28, 28)
    box.icon:SetPoint("LEFT", 8, 0)
    box.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    box.line1 = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    box.line1:SetPoint("TOPLEFT", box.icon, "TOPRIGHT", 8, 0)
    box.line1:SetJustifyH("LEFT")
    box.line2 = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    box.line2:SetPoint("TOPLEFT", box.line1, "BOTTOMLEFT", 0, -2)
    box.line2:SetJustifyH("LEFT")
    box:SetScript("OnDragStart", function(self) if not N.db.trackerLock then self:StartMoving() end end)
    box:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, rel, x, y = self:GetPoint()
        N.db.trackerPos = { pt, rel, x, y }
    end)
    box:SetScript("OnClick", function(self, b)
        if b == "RightButton" then if N.UI then N.UI.Toggle() end return end
        -- put a map waypoint on the next node, when the game supports it
        local mapID = self.mapID
        if nextNode and mapID and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, nextNode.x, nextNode.y))
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
        end
    end)
    box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Forager")
        GameTooltip:AddLine("Click: put a map waypoint on the next node", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Right-click: open the window", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Drag: move this box", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local pos = N.db.trackerPos
    box:ClearAllPoints()
    if pos and pos[1] then box:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
    else box:SetPoint("TOP", UIParent, "TOP", 0, -140) end
    if N.WinLook then N.WinLook.Attach("tracker", box) end
    return box
end

function Pins.UpdateTracker()
    if not N.db.tracker then if box then box:Hide() end return end
    buildBox()
    local mapID, px, py = N.PlayerPosition()
    local s = N.Session.Current()
    -- hide when there is nothing to say
    if not mapID then box:Hide() return end
    Pins.BuildRoute(mapID, px, py)
    nextNode = route[1]
    box.mapID = mapID
    if nextNode and N.db.route then
        local m = N.BY_LABEL[nextNode.l]
        box.icon:SetTexture(m and N.ItemIcon(m.item) or 134400)
        local d = N.Yards(mapID, px, py, nextNode.x, nextNode.y)
        local dir = N.Compass(mapID, px, py, nextNode.x, nextNode.y)
        box.line1:SetText(("%s  |cffffd140%d yds %s|r"):format(nextNode.l, d, dir))
    else
        box.icon:SetTexture(N.ItemIcon(2770))
        box.line1:SetText(N.db.route and "No nodes learned here yet" or "Gathering log")
    end
    if s then
        local ore, herb = N.Session.Count(s)
        local worth = N.Session.Value(s)
        box.line2:SetText(("Session %s: %d ore, %d herbs, %s"):format(N.FormatTime(time() - s.start), ore, herb, N.FormatMoney(worth)))
    else
        box.line2:SetText(("%d nodes known in this zone"):format(N.ZoneList(mapID) and #N.ZoneList(mapID) or 0))
    end
    box:Show()
end

---------------------------------------------------------------------------
-- Driver
---------------------------------------------------------------------------
function Pins.RefreshAll()
    Pins.UpdateTracker()
    Pins.RefreshWorld()
    Pins.RefreshMini()
end

N.AddHook("loaded", function()
    local driver = CreateFrame("Frame")
    local t, t2 = 0, 0
    driver:SetScript("OnUpdate", function(_, dt)
        t, t2 = t + dt, t2 + dt
        if t >= 0.2 then
            t = 0
            Pins.RefreshMini()
        end
        if t2 >= 1 then
            t2 = 0
            Pins.UpdateTracker()
            if WorldMapFrame and WorldMapFrame:IsShown() then Pins.RefreshWorld() end
        end
    end)
    local zoomWatch = CreateFrame("Frame")
    zoomWatch:SetScript("OnUpdate", function()
        if not (worldOverlay and WorldMapFrame and WorldMapFrame:IsShown()) then return end
        local sc = worldOverlay:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if not sc or sc <= 0 then return end
        if sc ~= Pins.curScale then
            Pins.curScale = sc
            -- while zooming: keep every pin the same size on screen, nothing else changes
            local size = (N.db.pinSize or 14) * (Pins.sizeFactor or 1) / math.max(sc, 0.05)
            for i = 1, used.world do
                local pin = pool.world[i]
                if pin then setPinSize(pin, size) end
            end
            Pins.settleAt = GetTime() + 0.35
        elseif Pins.settleAt and GetTime() >= Pins.settleAt then
            -- the zoom stopped: thin the pins out again for the new size
            Pins.settleAt = nil
            Pins.zoomGen = (Pins.zoomGen or 0) + 1
            Pins.RefreshWorld()
        end
    end)
    N.On("PLAYER_ENTERING_WORLD", function()
        if not WorldMapFrame and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_WorldMap") end
        ensureWorld()
        if WorldMapFrame and not Pins.hooked then
            Pins.hooked = true
            WorldMapFrame:HookScript("OnShow", function() Pins.rev = (Pins.rev or 0) + 1 Pins.RefreshWorld() end)
            pcall(hooksecurefunc, WorldMapFrame, "OnMapChanged", function() Pins.RefreshWorld() end)
            local api = _G.OpenMapAPI
            if api and api.RegisterCallback then
                local owner = {}
                local function again() if WorldMapFrame:IsShown() then Pins.RefreshWorld() end end
                pcall(api.RegisterCallback, owner, "OpenMap_StitchedChanged", again)
                pcall(api.RegisterCallback, owner, "OpenMap_ViewChanged", again)
            end
        end
        Pins.RefreshAll()
    end)
    for _, ev in ipairs({ "SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED", "PLAYER_LOGIN" }) do
        pcall(function()
            N.On(ev, function() N.Professions(true) Pins.rev = (Pins.rev or 0) + 1 Pins.RefreshMini() if WorldMapFrame and WorldMapFrame:IsShown() then Pins.RefreshWorld() end end)
        end)
    end
    N.AddHook("nodesChanged", function() Pins.rev = (Pins.rev or 0) + 1 Pins.RefreshMini() if WorldMapFrame and WorldMapFrame:IsShown() then Pins.RefreshWorld() end end)
    N.AddHook("session", function() Pins.UpdateTracker() end)
    N.AddHook("scan", function()
        local changed = Pins.UpdateCovered()
        Pins.RefreshMini()
        if changed and WorldMapFrame and WorldMapFrame:IsShown() then Pins.rev = (Pins.rev or 0) + 1 Pins.RefreshWorld() end
    end)
end)
