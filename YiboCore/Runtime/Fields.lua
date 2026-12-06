local Core = _G.YiboCore

local Fields = {}
Core.Fields = Fields
Fields._definitions = Fields._definitions or {}

local function Copy(value) return Core.Defaults:Copy(value) end

-- `requires` (string or list of target feature IDs, `target-features:1`):
-- a field whose features are not present on this client never registers, so
-- every picker, table, hover and filter built from GetByConsumer follows.
local function Requires(value)
    if value == nil then return nil end
    if type(value) == "string" then return { value } end
    if type(value) ~= "table" then return false end
    local list = {}
    for _, feature in ipairs(value) do
        if type(feature) ~= "string" or feature == "" then return false end
        list[#list + 1] = feature
    end
    return list
end

function Fields:IsSupportedOnTarget(requires)
    if requires == nil then return true end
    if not Core.Target then return false end
    return Core.Target:HasAll(requires)
end

function Fields:Register(owner, definition)
    if type(owner) ~= "string" or owner == "" then return nil, Core:Text("CORE.FIELDS_MUST_DECLARE_OWNER") end
    if type(definition) ~= "table" then return nil, Core:Text("CORE.FIELD_DEFINITION_CANNOT_BE_EMPTY") end
    if type(definition.id) ~= "string" or definition.id == "" then return nil, Core:Text("CORE.FIELDS_REQUIRE_ID") end
    if type(definition.consumer) ~= "string" or definition.consumer == "" then return nil, Core:Text("CORE.FIELDS_REQUIRE_CONSUMER") end
    if type(definition.domain) ~= "string" or not Core.DataDomains._definitions[definition.domain] then return nil, Core:Text("CORE.FIELDS_MUST_REFERENCE_A_REGISTERED_DOMAIN") end
    if definition.resource ~= nil and (type(definition.resource) ~= "string" or not Core.Resources:Get(definition.resource)) then return nil, Core:Text("CORE.FIELDS_MUST_REFERENCE_A_REGISTERED_RESOURCE") end
    if type(definition.Read) ~= "function" then return nil, Core:Text("CORE.FIELDS_REQUIRE_A_READ_CALLBACK") end
    local requires = Requires(definition.requires)
    if requires == false then return nil, "invalid-requires" end
    -- Not an error: the field simply does not exist on this client target.
    if not self:IsSupportedOnTarget(requires) then return nil, "target-unsupported" end
    if self._definitions[definition.id] then return nil, Core:Text("CORE.FIELD_ID_IS_ALREADY_OWNED_BY") .. self._definitions[definition.id].owner .. Core:Text("CORE.PUNCTUATION_79") .. definition.id end
    local order = tonumber(definition.order)
    if not order then return nil, Core:Text("CORE.FIELDS_REQUIRE_A_NUMERIC_ORDER") end
    local claimed, errorMessage = Core.Registry:ClaimResource("field", definition.id, owner, { consumer = definition.consumer, domain = definition.domain })
    if not claimed then return nil, errorMessage end
    local entry = {
        id = definition.id, owner = owner, consumer = definition.consumer, domain = definition.domain, resource = definition.resource,
        title = definition.title or definition.id, order = order, width = tonumber(definition.width) or 80,
        minWidth = tonumber(definition.minWidth), maxWidth = tonumber(definition.maxWidth), gapAfter = tonumber(definition.gapAfter),
        defaultVisible = definition.defaultVisible == true, defaultPreviewVisible = definition.defaultPreviewVisible == true,
        align = definition.align == "RIGHT" and "RIGHT" or "LEFT", Read = definition.Read, Format = definition.Format,
        GetIcon = definition.GetIcon, GetTrailingIcons = definition.GetTrailingIcons, GetColor = definition.GetColor,
        -- Optional: IsApplicable(character) false for every row in a view
        -- hides the column there; GetTooltip(value, character) returns lines.
        IsApplicable = type(definition.IsApplicable) == "function" and definition.IsApplicable or nil,
        GetTooltip = type(definition.GetTooltip) == "function" and definition.GetTooltip or nil,
        requires = requires,
    }
    self._definitions[entry.id] = entry
    return entry
end

function Fields:GetByConsumer(consumer)
    local result = {}
    for _, field in pairs(self._definitions) do
        if field.consumer == consumer and self:IsSupportedOnTarget(field.requires) then result[#result + 1] = field end
    end
    if consumer == "character-archive" and Core.ArchiveFields then
        for _, field in ipairs(Core.ArchiveFields:GetDefinitions(result)) do result[#result + 1] = field end
    end
    table.sort(result, function(left, right) return left.order == right.order and left.id < right.id or left.order < right.order end)
    return result
end

function Fields:GetValue(character, field)
    if field.archiveProvider then return Core.ArchiveFields:GetCell(character, field) end
    local domain = character and character.domains and character.domains[field.domain]
    return field.Read(character, domain and Copy(domain.data) or nil, domain and domain.state)
end

function Fields:FormatValue(character, field, snapshot)
    if field.archiveProvider then return Core.ArchiveFields:FormatValue(character, field, snapshot) end
    local value = self:GetValue(character, field)
    if field.Format then return field.Format(value, character), value end
    return value == nil and "—" or tostring(value), value
end

-- v2: definitions may declare `requires` (target features).
Core.Capabilities:Register("fields", 2)
