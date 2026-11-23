-- Nodehound data: the ores and herbs it knows, and how a name on the minimap becomes one of them.
local ADDON_NAME, N = ...

-- label is the word a node's name contains ("Copper Vein" -> Copper). The longest label that fits wins,
-- so Dark Iron Deposit is Dark Iron and Truesilver Deposit is Truesilver, not Iron or Silver.
-- prof: M mining, H herbalism. item: the main thing the node gives (used to recognise a gather from loot).
N.MATERIALS = {
    { label = "Copper", prof = "M", item = 2770 },
    { label = "Tin", prof = "M", item = 2771 },
    { label = "Iron", prof = "M", item = 2772 },
    { label = "Silver", prof = "M", item = 2775 },
    { label = "Gold", prof = "M", item = 2776 },
    { label = "Mithril", prof = "M", item = 3858 },
    { label = "Thorium", prof = "M", item = 10620 },
    { label = "Incendicite", prof = "M", item = 3340 },
    { label = "Lesser Bloodstone", prof = "M", item = 4278 },
    { label = "Indurium", prof = "M", item = 5833 },
    { label = "Truesilver", prof = "M", item = 7911 },
    { label = "Dark Iron", prof = "M", item = 11370 },

    { label = "Silverleaf", prof = "H", item = 765 },
    { label = "Peacebloom", prof = "H", item = 2447 },
    { label = "Earthroot", prof = "H", item = 2449 },
    { label = "Mageroyal", prof = "H", item = 785 },
    { label = "Briarthorn", prof = "H", item = 2450 },
    { label = "Bruiseweed", prof = "H", item = 2453 },
    { label = "Wild Steelbloom", prof = "H", item = 3355 },
    { label = "Kingsblood", prof = "H", item = 3356 },
    { label = "Liferoot", prof = "H", item = 3357 },
    { label = "Khadgar's Whisker", prof = "H", item = 3358 },
    { label = "Grave Moss", prof = "H", item = 3369 },
    { label = "Fadeleaf", prof = "H", item = 3818 },
    { label = "Wintersbite", prof = "H", item = 3819 },
    { label = "Stranglekelp", prof = "H", item = 3820 },
    { label = "Goldthorn", prof = "H", item = 3821 },
    { label = "Firebloom", prof = "H", item = 4625 },
    { label = "Purple Lotus", prof = "H", item = 8831 },
    { label = "Arthas' Tears", prof = "H", item = 8836 },
    { label = "Sungrass", prof = "H", item = 8838 },
    { label = "Blindweed", prof = "H", item = 8839 },
    { label = "Ghost Mushroom", prof = "H", item = 8845 },
    { label = "Gromsblood", prof = "H", item = 8846 },
    { label = "Dreamfoil", prof = "H", item = 13463 },
    { label = "Golden Sansam", prof = "H", item = 13464 },
    { label = "Mountain Silversage", prof = "H", item = 13465 },
    { label = "Plaguebloom", prof = "H", item = 13466 },
    { label = "Icecap", prof = "H", item = 13467 },
    { label = "Black Lotus", prof = "H", item = 13468 },
}

N.BY_LABEL, N.BY_ITEM = {}, {}
for _, m in ipairs(N.MATERIALS) do
    m.lower = m.label:lower()
    N.BY_LABEL[m.label] = m
    N.BY_ITEM[m.item] = m
end

-- the game's tracking spells: Find Minerals and Find Herbs
N.TRACKING = { M = 2580, H = 2383 }

-- A node name from the minimap or from a tooltip -> its material (nil when it is not an ore or herb).
local cache = {}
function N.MaterialForName(name)
    if type(name) ~= "string" or name == "" then return nil end
    local hit = cache[name]
    if hit ~= nil then return hit or nil end
    local low = name:lower()
    local best
    for _, m in ipairs(N.MATERIALS) do
        if low:find(m.lower, 1, true) and (not best or #m.lower > #best.lower) then best = m end
    end
    -- a vein or deposit is an ore node; a lone metal word on a player's name must not count
    if best and best.prof == "M" and not (low:find("vein", 1, true) or low:find("deposit", 1, true) or low:find("mineral", 1, true) or low:find("node", 1, true)) then
        best = nil
    end
    cache[name] = best or false
    return best
end

function N.ItemIcon(item)
    local getter = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if getter then
        local _, _, _, _, icon = getter(item)
        if icon then return icon end
    end
    return 134400
end

function N.ItemName(item)
    local getter = C_Item and C_Item.GetItemInfo or GetItemInfo
    local name = getter and getter(item)
    return name or (N.BY_ITEM[item] and N.BY_ITEM[item].label) or tostring(item)
end

function N.SellPrice(item)
    local getter = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not getter then return 0 end
    local _, _, _, _, _, _, _, _, _, _, price = getter(item)
    return price or 0
end
