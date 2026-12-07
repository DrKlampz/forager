local ADDON_NAME, N = ...
-- Window customization (see Look.lua). Opens from the minimap button (Alt-click) or the window's Options button.
if not N.WinLook then return end
local function Options()
    local L = N.WinLook
    local db = function() return N.db end
    local function redraw() N.Fire("nodesChanged") if N.Pins then N.Pins.UpdateTracker() end end
    local function scanOpts() if N.Scan then N.Scan.Clear() end end
    local mmdb = function() return N.db.minimap end
    return { sections = {
        { id = "learn", title = "Finding nodes", open = true, rows = {
            L.Koff("Learn nodes from the game's own herb and ore dots", db, "scan", scanOpts),
            L.Note("This needs Find Herbs or Find Minerals switched on (the tracking button next to the minimap). It reads the minimap a few points at a time, never in combat. /forager scan says what it is doing. Gathering a node always teaches it, with or without tracking."),
            L.Choice("A gathered node shows dim for", db, "respawnMinutes", { { 3, "3 minutes" }, { 5, "5 minutes" }, { 10, "10 minutes" }, { 15, "15 minutes" } }, redraw),
        } },
        { id = "maps", title = "Pins", open = true, rows = {
            L.Koff("Pins on the world map", db, "worldMap", redraw),
            L.Koff("Pins on the minimap", db, "minimapPins", redraw),
            L.Koff("Zone guide box at the bottom left of the world map", db, "zoneInfo"),
            L.Slider("World map icon size", db, "pinSize", 4, 40, 1, "%d", redraw),
            L.Slider("Minimap icon size", db, "miniPinSize", 4, 60, 1, "%d", redraw),
            L.Slider("Hide a pin when a real node shows within (yards)", db, "coverYards", 5, 40, 1, "%d", function() if N.Pins and N.Pins.UpdateCovered then N.Pins.UpdateCovered() end redraw() end),
            L.Koff("Show icons when zoomed out to a continent or the world", db, "pinsFar", redraw),
            L.Koff("Only show herbs and ore for the professions this character has", db, "needProf", redraw),
            L.Koff("Show herb and ore spawn points from ForeverDB.net", db, "spawns", redraw),
            L.Koff("Include Classic spawn points nobody has seen in Forever", db, "showClassic", redraw),
            L.Choice("Most spawn points on the world map", db, "maxSpawn", { { 100, "100" }, { 200, "200" }, { 350, "350" }, { 600, "600" }, { 1000, "1000" } }, redraw),
            L.Slider("Pin opacity", db, "pinAlpha", 0.3, 1, 0.05, "%.2f", redraw),
            L.Koff("Dim nodes that were gathered or found missing", db, "fadeDown", redraw),
        } },
        { id = "route", title = "Route and tracker box", open = true, rows = {
            L.Koff("Work out the next node to visit", db, "route", redraw),
            L.Koff("Draw the route on the world map", db, "routeLines", redraw),
            L.Koff("Show the tracker box (next node, distance, session so far)", db, "tracker", redraw),
            L.Koff("Lock the tracker box in place", db, "trackerLock"),
            L.Note("Click the tracker box to put a map waypoint on the next node. Drag it to move it."),
        } },
        { id = "extras", title = "Display", rows = {
            L.Koff("Show the minimap button", mmdb, "show", function() if N.UI and N.UI.UpdateMinimap then N.UI.UpdateMinimap() end end),
            L.Choice("Sessions kept", db, "keepSessions", { { 10, "10" }, { 20, "20" }, { 50, "50" } }),
        } },
    } }
end

N.WinLook.Setup({
    options = Options,
    title = "Forager",
    syncDefault = false,
    media = "Interface\\AddOns\\Forager\\Media\\",
    db = function() return ForagerDB end,
    windows = {
        { id = "main", name = "Main window", global = "ForagerFrame", strip = "backdrop", hide = { "bar" }, defaultOn = true, title = function(f) return f.title end, close = function(f) return f.closeBtn end },
        { id = "tracker", name = "Tracker box", global = "ForagerTracker", strip = "backdrop", noScale = true },
    },
})
