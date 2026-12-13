local _, Addon = ...
local Catalog = Addon.Catalog

function Catalog:ResolveSourceType(sourceType, itemID)
    -- Forever can report CantCollect for collected recipe products.
    -- Preserve explicit acquisition types and unknown non-recipe items.
    if (sourceType == nil or sourceType == 0 or sourceType == 6) and Addon.CraftedItems[itemID] then
        return 8
    end
    return sourceType
end
