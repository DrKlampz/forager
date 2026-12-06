-- Forager window: Nodes (what is known and what to show) and Sessions (what you gathered). Plain frames, no libraries.
local ADDON_NAME, N = ...
local UI = {}
N.UI = UI

local frame
local tab = "nodes"
local ROWS = 13
local ROW_H = 24

local function Button(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

-- rows shown in the current tab
local data = {}

local function nodeRows()
    wipe(data)
    local counts = {}
    for mapID, list in pairs(N.nodes or {}) do
        for _, n in ipairs(list) do
            local c = counts[n.l]
            if not c then c = { total = 0, here = 0 } counts[n.l] = c end
            c.total = c.total + 1
        end
    end
    local here = select(1, N.PlayerPosition())
    for _, n in ipairs(here and N.ZoneList(here) or {}) do
        if counts[n.l] then counts[n.l].here = counts[n.l].here + 1 end
    end
    local sTotal, sHere = {}, {}
    if N.Spawns and N.Spawns.Totals then sTotal, sHere = N.Spawns.Totals(here) end
    for _, m in ipairs(N.MATERIALS) do
        local c = counts[m.label]
        local st, sh = sTotal[m.label] or 0, sHere[m.label] or 0
        if c or st > 0 then
            c = c or { total = 0, here = 0 }
            data[#data + 1] = { kind = "node", m = m, total = c.total, here = c.here, spawns = st, spawnsHere = sh }
        end
    end
    return data
end

local function sessionRows()
    wipe(data)
    local cur = N.Session.Current()
    if cur then data[#data + 1] = { kind = "session", s = cur, live = true } end
    for _, s in ipairs(N.db.sessions or {}) do data[#data + 1] = { kind = "session", s = s } end
    return data
end

local function rowsFor() return tab == "nodes" and nodeRows() or sessionRows() end

local function Fill()
    if not (frame and frame:IsShown() and N.db) then return end
    local rows = rowsFor()
    local total, zones = N.CountNodes()
    local scanWhy = N.Scan and N.Scan.IsSupported() and N.Scan.IsEnabled()
    if tab == "nodes" then
        local sp = 0
        if N.Spawns and N.Spawns.Totals then for _, v in pairs((N.Spawns.Totals())) do sp = sp + v end end
        frame.head:SetText(("%d nodes learned in %d zones, %d built-in spawn points\nScan: %s"):format(total, zones, sp,
            not (N.Scan and N.Scan.IsSupported()) and "|cffff9040not possible on this client|r"
            or (not N.db.scan) and "|cffff5555off|r"
            or (N.Scan.Pause() and ("|cffffd140paused (" .. N.Scan.Pause() .. ")|r") or "|cff40ff40running|r")))
        frame.sub:SetText("Tick a material to show it on the maps. Right-click a pin to forget a node.")
    else
        local s = N.Session.Current()
        frame.head:SetText(s and ("Session running: " .. N.FormatTime(time() - s.start)) or "No session running.")
        frame.sub:SetText("A session starts with your first gather and ends after 20 quiet minutes.")
    end
    local offset = FauxScrollFrame_GetOffset(frame.scroll)
    FauxScrollFrame_Update(frame.scroll, #rows, ROWS, ROW_H)
    frame.empty:SetShown(#rows == 0)
    frame.empty:SetText(tab == "nodes" and "Nothing yet. Gather something, or turn on Find Herbs or Find Minerals and walk around."
        or "Nothing yet. Mine or pick something and a session starts by itself.")
    for i = 1, ROWS do
        local r, e = frame.rows[i], rows[i + offset]
        if e then
            r:Show()
            if e.kind == "node" then
                r.check:Show()
                r.check:SetChecked(not N.db.hidden[e.m.label])
                r.icon:SetTexture(N.ItemIcon(e.m.item)) r.icon:Show()
                r.name:SetText(e.m.label .. (e.m.prof == "M" and "  |cff9a9aa0ore|r" or "  |cff6cc060herb|r"))
                r.a:SetText(("%d here"):format(e.here + (e.spawnsHere or 0)))
                r.b:SetText(("%d known"):format(e.total + (e.spawns or 0)))
                r.entry = e
            else
                local s = e.s
                r.check:Hide() r.icon:Hide()
                local ore, herb = N.Session.Count(s)
                r.name:SetText((e.live and "|cff40ff40Now|r  " or (date("%b %d", s.start) .. "  ")) .. (s.zone or "?"))
                r.a:SetText(("%d ore, %d herbs"):format(ore, herb))
                r.b:SetText(N.FormatTime(((s.stop or s.last or time()) - s.start)) .. "  " .. N.FormatMoney(N.Session.Value(s)))
                r.entry = e
            end
        else
            r:Hide()
        end
    end
    frame.btnA:SetText(tab == "sessions" and (N.Session.Current() and "End session" or "Start session") or "Show all")
    frame.btnB:SetText(tab == "sessions" and "Clear history" or "Hide all")
end

local function Build()
    if frame then return end
    frame = N.WinLook.NewWindow("ForagerFrame")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetSize(540, 490)
    if N.WinLook then N.WinLook.Attach("main", frame) end
    frame:SetPoint("CENTER", 200, 0)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetClampedToScreen(true)
    if frame.TitleText then frame.TitleText:SetText("|cff7fd06fForager|r") end
    if UISpecialFrames then table.insert(UISpecialFrames, "ForagerFrame") end

    frame.tabNodes = Button(frame, "Nodes", 90, function() tab = "nodes" frame.scroll:SetVerticalScroll(0) Fill() end)
    frame.tabNodes:SetPoint("TOPLEFT", 14, -30)
    frame.tabSessions = Button(frame, "Sessions", 90, function() tab = "sessions" frame.scroll:SetVerticalScroll(0) Fill() end)
    frame.tabSessions:SetPoint("LEFT", frame.tabNodes, "RIGHT", 4, 0)

    frame.head = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.head:SetPoint("TOPLEFT", 18, -64)
    frame.head:SetWidth(500) frame.head:SetSpacing(4) frame.head:SetJustifyH("LEFT")
    frame.sub = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.sub:SetPoint("TOPLEFT", 18, -102)
    frame.sub:SetWidth(500) frame.sub:SetJustifyH("LEFT")

    frame.scroll = CreateFrame("ScrollFrame", "ForagerScroll", frame, "FauxScrollFrameTemplate")
    frame.scroll:SetPoint("TOPLEFT", 14, -124)
    frame.scroll:SetSize(480, ROWS * ROW_H)
    frame.scroll:SetScript("OnVerticalScroll", function(self, offset) FauxScrollFrame_OnVerticalScroll(self, offset, ROW_H, Fill) end)

    frame.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, frame)
        r:SetSize(480, ROW_H)
        r:SetPoint("TOPLEFT", 18, -124 - (i - 1) * ROW_H)
        r.check = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
        r.check:SetSize(22, 22) r.check:SetPoint("LEFT", 0, 0)
        r.check:SetScript("OnClick", function(self)
            local e = r.entry
            if e and e.kind == "node" then
                N.db.hidden[e.m.label] = (not self:GetChecked()) or nil
                N.Fire("nodesChanged")
            end
        end)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18) r.icon:SetPoint("LEFT", r.check, "RIGHT", 2, 0)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetWidth(190) r.name:SetJustifyH("LEFT") r.name:SetWordWrap(false)
        r.a = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.a:SetPoint("LEFT", r.name, "RIGHT", 4, 0)
        r.a:SetWidth(110) r.a:SetJustifyH("LEFT")
        r.b = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.b:SetPoint("LEFT", r.a, "RIGHT", 4, 0)
        r.b:SetWidth(120) r.b:SetJustifyH("RIGHT")
        -- session rows: hover for what was gathered
        r:EnableMouse(true)
        r:SetScript("OnEnter", function(self)
            local e = self.entry
            if not (e and e.kind == "session") then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(e.s.zone or "Session")
            local ids = {}
            for id in pairs(e.s.items or {}) do ids[#ids + 1] = id end
            table.sort(ids, function(a, b2) return e.s.items[a] > e.s.items[b2] end)
            for _, id in ipairs(ids) do
                GameTooltip:AddDoubleLine(N.ItemName(id), tostring(e.s.items[id]), 1, 1, 1, 0.8, 0.8, 0.8)
            end
            local secs = ((e.s.stop or e.s.last or time()) - e.s.start)
            if secs > 0 then
                local ore, herb = N.Session.Count(e.s)
                GameTooltip:AddLine(("%.0f gathered per hour"):format((ore + herb) / secs * 3600), 0.6, 0.6, 0.6)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        frame.rows[i] = r
    end
    frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    frame.empty:SetPoint("TOPLEFT", 22, -134)
    frame.empty:SetWidth(480) frame.empty:SetJustifyH("LEFT")

    frame.btnA = Button(frame, "", 110, function()
        if tab == "sessions" then
            if N.Session.Current() then N.Session.End() else N.Session.Start() end
        else
            wipe(N.db.hidden) N.Fire("nodesChanged")
        end
        Fill()
    end)
    frame.btnA:SetPoint("BOTTOMLEFT", 14, 14)
    frame.btnB = Button(frame, "", 110, function()
        if tab == "sessions" then
            wipe(N.db.sessions)
        else
            for _, m in ipairs(N.MATERIALS) do N.db.hidden[m.label] = true end
            N.Fire("nodesChanged")
        end
        Fill()
    end)
    frame.btnB:SetPoint("LEFT", frame.btnA, "RIGHT", 6, 0)
    local opts = Button(frame, "Options and looks", 130, function() if N.WinLook then N.WinLook.Toggle() end end)
    opts:SetPoint("BOTTOMRIGHT", -14, 14)

    frame:SetScript("OnUpdate", function(self, dt)
        self.t = (self.t or 0) + dt
        if self.t > 1 then self.t = 0 Fill() end
    end)
    frame:SetScript("OnShow", Fill)
    frame:Hide()
end

function UI.Refresh() Fill() end
function UI.Toggle()
    Build()
    frame:SetShown(not frame:IsShown())
    Fill()
end

---------------------------------------------------------------------------
-- Minimap button: left window, right pins on/off, Alt-click options and looks, Shift-click new session
---------------------------------------------------------------------------
local btn
local function Place(angle)
    local a = math.rad(angle or N.db.minimap.angle or 200)
    local r = (Minimap:GetWidth() / 2) + 5
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end
local function DragUpdate()
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    local atan2 = math.atan2 or atan2
    local angle = math.deg(atan2(cy / scale - my, cx / scale - mx)) % 360
    N.db.minimap.angle = angle
    Place(angle)
end
local function MakeMinimap()
    if btn or not Minimap or not N.db.minimap.show then return end
    btn = CreateFrame("Button", "ForagerMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("HIGH")
    btn:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(22, 22) bg:SetPoint("CENTER")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20) icon:SetPoint("CENTER")
    icon:SetTexture(N.ItemIcon(2770))
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(52, 52) border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnClick", function(_, b)
        GameTooltip:Hide()
        if IsAltKeyDown and IsAltKeyDown() and N.WinLook then N.WinLook.Toggle() return end
        if IsShiftKeyDown and IsShiftKeyDown() and b == "RightButton" then
            N.db.minimapPins = not N.db.minimapPins
            N.Print("Minimap pins " .. (N.db.minimapPins and "shown." or "hidden."))
            N.Fire("nodesChanged")
            if N.Pins and N.Pins.UpdateTracker then pcall(N.Pins.UpdateTracker) end
            return
        end
        if IsShiftKeyDown and IsShiftKeyDown() then
            if N.Session.Current() then N.Session.End() else N.Session.Start() end
            N.Print(N.Session.Current() and "Session started." or "Session ended.")
            return
        end
        if b == "RightButton" then
            local on = not (N.db.worldMap or N.db.minimapPins)
            N.db.worldMap, N.db.minimapPins = on, on
            N.Print("Pins " .. (on and "shown." or "hidden."))
            N.Fire("nodesChanged")
        else
            UI.Toggle()
        end
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local total = N.CountNodes()
        GameTooltip:AddLine("|cff7fd06fForager|r  " .. total .. " nodes known")
        GameTooltip:AddLine("Left-click: window", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Right-click: pins on or off", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Shift+right-click: minimap pins only on or off", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Alt-click: options and looks", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Shift-click: start or end a session", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Drag: move this button", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Place()
end
function UI.UpdateMinimap()
    if N.db.minimap.show then
        MakeMinimap()
        if btn then btn:Show() end
    elseif btn then
        btn:Hide()
    end
end
N.AddHook("loaded", function() N.On("PLAYER_LOGIN", MakeMinimap) end)

function Forager_OnAddonCompartmentClick() UI.Toggle() end
