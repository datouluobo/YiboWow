local Addon = _G.YiboVault
local Browse = {}
Addon.StorageBrowse = Browse
Browse.__index = Browse

function Browse:New(source)
    return setmetatable({ normal = { source = source } }, self)
end

function Browse:SetQuery(text)
    local query = (text or ""):match("^%s*(.-)%s*$"):lower()
    if query == "" then
        self.search = nil
    elseif not self.search then
        self.search = { owner = self.normal.owner, source = self.normal.source }
    end
    return query, self.search ~= nil
end

function Browse:Selection()
    return self.search or self.normal
end

function Browse:SelectOwner(key, resetSource)
    local selection = self:Selection()
    if resetSource then selection.source = nil end
    selection.owner = key
end

function Browse:SelectSource(source, enabled)
    local selection = self:Selection()
    if not enabled or selection.source == source then return false end
    selection.source = source
    return true
end

function Browse:ResolveOwner(selection, owners, byKey, fallback)
    return byKey[selection.owner] or byKey[fallback] or owners[1]
end

function Browse:ResolveSource(preferred, tabs, excluded)
    local first
    for _, tab in ipairs(tabs) do
        if tab.enabled and tab.id ~= excluded then
            if tab.id == preferred then return preferred end
            first = first or tab.id
        end
    end
    return first
end

function Browse:GroupRecords(records, transit, query, getName, sourceKey, allowedOwners)
    local byKey, ordered, names = {}, {}, {}
    local function AddRecords(entries)
        for _, record in ipairs(entries or {}) do
            local key = record.guildKey or record.characterID
            if key and (not allowedOwners or allowedOwners[key]) then
                local itemID = record.itemID
                local matches = query == "" or tostring(itemID):find(query, 1, true)
                if not matches then
                    local name = names[itemID]
                    if name == nil then
                        name = (getName(record) or ""):lower()
                        names[itemID] = name
                    end
                    matches = name:find(query, 1, true)
                end
                if matches then
                    local group = byKey[key]
                    if not group then
                        group = { id = key, guildKey = record.guildKey, guildName = record.guildName,
                            records = {}, bySource = {}, quantity = 0 }
                        byKey[key] = group
                        ordered[#ordered + 1] = group
                    end
                    group.records[#group.records + 1] = record
                    local source = sourceKey and sourceKey(record) or record.source
                    local bucket = group.bySource[source]
                    if not bucket then
                        bucket = {}
                        group.bySource[source] = bucket
                    end
                    bucket[#bucket + 1] = record
                    group.quantity = group.quantity + record.quantity
                end
            end
        end
    end
    AddRecords(records)
    AddRecords(transit)
    return byKey, ordered
end

function Browse.CompareSource(left, right)
    return tostring(left.sourceID) < tostring(right.sourceID)
end

function Browse:SearchResults(owners, groups, size, inset, rowHeight)
    local Theme = _G.YiboCore.UITheme
    local slots, results, sections, labelWidth = {}, {}, {}, 150
    for _, owner in ipairs(owners) do
        local first = #slots + 1
        local group = groups[owner.key]
        -- Tabs supply display order and localized names, never search eligibility.
        for _, tab in ipairs(owner.tabs) do
            local records = group and group.bySource[tab.id]
            if records then
                local source = owner.guildKey and (Addon:T("TEXT.GUILD_BANK_973C01") .. " · " .. tab.label) or tab.label
                labelWidth = math.max(labelWidth, Theme:MeasureText(Theme.Font.assist, source))
                table.sort(records, self.CompareSource)
                -- Keep the first real record for tooltip/actions; only the label sums stacks.
                local byVariant = {}
                for _, record in ipairs(records) do
                    local link = record.itemLink
                    local payload = link and (link:match("|H([^|]+)|h") or link)
                    local key = table.concat({ record.itemID, record.variantKey or "", payload or "",
                        record.mailStatus or "", record.senderCharacterID or record.senderName or "" }, "\031")
                    local result = byVariant[key]
                    if not result then
                        result = { source = source, quantity = 0,
                            hiddenGuildKey = owner.hidden and owner.guildKey or nil }
                        byVariant[key] = result
                        slots[#slots + 1] = record
                        results[#slots] = result
                    end
                    result.quantity = result.quantity + record.quantity
                end
            end
        end
        if #slots >= first then
            sections[#sections + 1] = { first = first, count = #slots - first + 1, label = owner.label,
                class = owner.character and owner.character.class }
        end
    end
    return slots, results, { sections = sections, preferredWidth = size + Theme.Space.xs + math.ceil(labelWidth) + 4,
        gap = Theme.Space.sm, inset = inset, rowHeight = rowHeight }
end
