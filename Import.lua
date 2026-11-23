-- Import: if the Gatherer add-on is installed, bring over the nodes it has already learned. Each of its nodes is
-- taken once (tracked by its id), so this can run at every login without doubling anything up.
local ADDON_NAME, N = ...

function N.ImportGatherer(quiet)
    local db = _G.GathererDB
    if type(db) ~= "table" or type(db.nodes) ~= "table" then
        if not quiet then print("|cff6cc060Forager:|r no Gatherer data found.") end
        return 0
    end
    N.db.imported = N.db.imported or {}
    local added = 0
    for mapID, list in pairs(db.nodes) do
        if type(mapID) == "number" and type(list) == "table" then
            for _, g in ipairs(list) do
                if type(g) == "table" and g.id and not N.db.imported[g.id] and type(g.x) == "number" and type(g.y) == "number" then
                    local m = g.materialItemID and N.BY_ITEM[g.materialItemID]
                    if m then
                        local node = N.FindNode(mapID, m.label, g.x, g.y)
                        if not node then
                            N.Learn(mapID, m.label, g.x, g.y, (g.emptyAt and g.emptyAt > 0) and "down" or nil)
                            added = added + 1
                        end
                    end
                    N.db.imported[g.id] = true
                end
            end
        end
    end
    if added > 0 or not quiet then
        print(("|cff6cc060Forager:|r imported %d node%s from Gatherer."):format(added, added == 1 and "" or "s"))
    end
    return added
end

N.AddHook("loaded", function()
    N.On("PLAYER_ENTERING_WORLD", function() N.ImportGatherer(true) end)
end)
