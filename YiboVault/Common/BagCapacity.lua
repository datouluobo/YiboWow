local Addon = _G.YiboVault
local Capacity = {}
Addon.BagCapacity = Capacity

-- Native MoP container family masks. Keep client identifiers in the target layer.
-- This is a label lookup, not a catalog of obtainable bags.
local families = {
    [0] = "GENERAL", [1] = "ARROWS", [2] = "BULLETS", [4] = "SOUL",
    [8] = "LEATHER", [16] = "INSCRIPTION", [32] = "HERBS", [64] = "ENCHANTING",
    [128] = "ENGINEERING", [256] = "KEYS", [512] = "GEMS", [1024] = "MINING",
    [2048] = "BOUND", [4096] = "PETS", [8192] = "TOKENS", [16384] = "QUEST",
    [32768] = "FISHING", [65536] = "COOKING",
}

local function ValidMask(value)
    return type(value) == "number" and value >= 0 and value % 1 == 0
end

function Capacity:ReadEquippedIcon(inventorySlot, bagID)
    if type(inventorySlot) ~= "function" or type(GetInventoryItemTexture) ~= "function" then return end
    local slotOK, slot = pcall(inventorySlot, bagID)
    if not slotOK or type(slot) ~= "number" or slot <= 0 then return end
    local iconOK, icon = pcall(GetInventoryItemTexture, "player", slot)
    if iconOK then return self:IconFileID(icon) end
end

function Capacity:IconFileID(icon)
    if not (type(issecretvalue) == "function" and issecretvalue(icon))
        and type(icon) == "number" and icon > 0 then return icon end
end

function Capacity:Format(area)
    if not area or not area.totalSlots then return "" end
    local prefix = area.completeCapacity and "" or Addon:T("TEXT.KNOWN_A96951")
    if area.freeSlots ~= nil then
        return Addon:T("CAPACITY.TOTAL_FREE", prefix, area.freeSlots, area.totalSlots)
    end
    return Addon:T("TEXT.S_TOTAL_SLOTS_D_E4410B", prefix, area.totalSlots)
end

local gatheringLabels = {
    HERBS = "CAPACITY.GATHERING_HERBS",
    MINING = "CAPACITY.GATHERING_MINING",
    LEATHER = "CAPACITY.GATHERING_LEATHER",
}

function Capacity:OccupancyLabels(area, source, gatheringBagID)
    local labels = {}
    if not area or not area.totalSlots then return labels end
    local usedSlots, allKnown, gatheringIndex = 0, true
    for _, location in ipairs(area.locations) do
        local cap = location.capacity
        if cap and cap.totalSlots and cap.totalSlots > 0 then
            local used = cap.freeSlots and (cap.totalSlots - cap.freeSlots) or location.recordCount
            if used and used >= 0 and used <= cap.totalSlots then
                usedSlots = usedSlots + used
            else
                used, allKnown = nil, false
            end
            local id = tonumber(location.locationKey)
            local icon = cap.icon or (id == 0 and "Interface/Icons/INV_Misc_Bag_08")
                or (cap.bagType == 32 and "Interface/Icons/INV_Misc_Bag_CenarionHerbBag")
                or (source == "bank" and "Interface/Icons/INV_Misc_Bag_10" or "Interface/Icons/INV_Misc_Bag_09")
            local ratio = Addon:T("CAPACITY.OCCUPIED", used or "?", cap.totalSlots)
            local icons = ("|T%s:18:18|t"):format(icon)
            if gatheringBagID and id == gatheringBagID then
                -- Keep the equipped bag art; a separate tool marks the dedicated slot.
                icons = "|TInterface/Icons/INV_Pick_02:18:18|t" .. icons
                gatheringIndex = #labels + 1
                local key = gatheringLabels[families[cap.bagType]] or "CAPACITY.GATHERING_BAG"
                ratio = Addon:T(key, ratio)
            end
            labels[#labels + 1] = icons .. " " .. ratio
        end
    end
    local key = area.capacityLocations == #area.locations and "CAPACITY.OCCUPIED_TOTAL"
        or "CAPACITY.OCCUPIED_KNOWN_TOTAL"
    labels[#labels + 1] = Addon:T(key, Addon:T("CAPACITY.OCCUPIED", allKnown and usedSlots or "?", area.totalSlots))
    return labels, gatheringIndex
end

function Capacity:Group(area, areaID)
    if type(area) ~= "table" then return {} end
    local grouped = {}
    local function Add(kind, count, order)
        if type(count) ~= "number" or count <= 0 or count % 1 ~= 0 then return end
        local key = "CAPACITY." .. kind
        local entry = grouped[key]
        if not entry then
            entry = { emptySlots = 0, emptyLabelKey = key, order = order }
            grouped[key] = entry
        end
        entry.emptySlots = entry.emptySlots + count
    end
    if areaID ~= "bags" and areaID ~= "bank" then
        Add("GENERAL", area.freeSlots, 0)
    elseif type(area.locations) == "table" then
        for _, location in ipairs(area.locations) do
            local cap = location.capacity
            if type(cap) == "table" and type(cap.totalSlots) == "number"
                and cap.totalSlots > 0 and type(cap.freeSlots) == "number"
                and cap.freeSlots <= cap.totalSlots then
                local mask = cap.bagType
                local valid = ValidMask(mask)
                local kind = valid and (families[mask] or "SPECIAL") or "UNKNOWN"
                Add(kind, cap.freeSlots, families[mask] and mask or (valid and 1000000000 or 1000000001))
            end
        end
    else
        -- Older snapshots can know a total without retaining its container types.
        Add("UNKNOWN", area.freeSlots, 1000000001)
    end
    local result = {}
    for _, entry in pairs(grouped) do result[#result + 1] = entry end
    table.sort(result, function(a, b) return a.order < b.order end)
    return result
end
