local Core = _G.YiboCore

-- character-order:1 — the single resolver for "which character order does
-- this surface use".  Every reader (account pages, hover previews, Character
-- Archive, Mail recipients, Vault tooltip scope) resolves through here.
--
-- Data model (YiboCoreDB.settings.accountView):
--   characterSort            = { mode, direction, pinCurrent }   -- SYSTEM
--   pageCharacterSorts[id]   = nil                  -- page follows system
--                            | { mode, direction }  -- page override
--                            | { mode = "custom" }  -- custom stores no direction
--   customCharacterOrder     = { characterID, ... } -- one global order
-- pinCurrent is system-only: pages never store or change it.
-- A page record is never filled from the system on read.  An invalid record
-- is treated as "follow" and removed.
local CharacterOrder = {}
Core.CharacterOrder = CharacterOrder

local EVENT = "CHARACTER_ORDER_CHANGED"
CharacterOrder.EVENT = EVENT

local MODES = { recent = true, name = true, level = true, custom = true }
-- Core's own pages always follow the system order.
local INTERNAL_PAGES = { overview = true, characters = true, settings = true, about = true, help = true }

local function DefaultDirection(mode)
    return mode == "name" and "asc" or "desc"
end
CharacterOrder.DefaultDirection = DefaultDirection

local function CopySystem(value)
    return { mode = value.mode, direction = value.direction, pinCurrent = value.pinCurrent == true }
end

local function View()
    local db = Core.Database and Core.Database:GetDB()
    if type(db) ~= "table" then return nil end
    db.settings = type(db.settings) == "table" and db.settings or {}
    db.settings.accountView = type(db.settings.accountView) == "table" and db.settings.accountView or {}
    local view = db.settings.accountView
    if type(view.pageCharacterSorts) ~= "table" then view.pageCharacterSorts = {} end
    return view
end

-- Override vs override, or override vs system: same visible order?
local function SameOrder(left, right)
    return left.mode == right.mode and (left.mode == "custom" or left.direction == right.direction)
end

local function RecordEquals(stored, normalized)
    if type(stored) ~= "table" or type(normalized) ~= "table" then return false end
    for key, value in pairs(stored) do if normalized[key] ~= value then return false end end
    for key, value in pairs(normalized) do if stored[key] ~= value then return false end end
    return true
end

local function ValidPageID(pageID)
    return type(pageID) == "string" and pageID ~= "" and pageID ~= "*"
end

function CharacterOrder:IsInternalPage(pageID)
    if INTERNAL_PAGES[pageID] then return true end
    local view = Core.AccountView
    local page = view and view._pages and view._pages[pageID]
    return page ~= nil and page.internal == true
end

-- Strict page-record normalizer: no fallback to the system layer.
function CharacterOrder:NormalizeOverride(value)
    if type(value) ~= "table" then return nil end
    local mode = value.mode == "seen" and "custom" or value.mode
    if not MODES[mode] then return nil end
    if mode == "custom" then return { mode = "custom" } end
    local direction = value.direction
    if direction ~= "asc" and direction ~= "desc" then direction = DefaultDirection(mode) end
    return { mode = mode, direction = direction }
end

function CharacterOrder:GetSystem()
    local view = View()
    return CopySystem(Core.CharacterSort:NormalizeSettings(view and view.characterSort))
end

-- Reads one page record, cleaning it in place when it is invalid, partial or
-- carries fields a page may not own (pinCurrent).  Never notifies: cleaning
-- does not change what the page already resolved to under these rules.
local function ReadOverride(self, view, pageID)
    if not (view and ValidPageID(pageID)) then return nil end
    local stored = view.pageCharacterSorts[pageID]
    if stored == nil then return nil end
    local normalized = self:NormalizeOverride(stored)
    if normalized and self:IsInternalPage(pageID) then normalized = nil end
    if not RecordEquals(stored, normalized) then view.pageCharacterSorts[pageID] = normalized end
    return normalized
end

-- Resolve(pageID) -> { mode, direction, pinCurrent, source, system }
-- pageID nil (or "*") resolves the system order itself.
function CharacterOrder:Resolve(pageID)
    local view = View()
    local system = self:GetSystem()
    local override = ReadOverride(self, view, pageID)
    local resolved = { system = CopySystem(system), pinCurrent = system.pinCurrent }
    if override then
        resolved.mode = override.mode
        resolved.direction = override.direction or DefaultDirection(override.mode)
        resolved.source = "page"
    else
        resolved.mode, resolved.direction, resolved.source = system.mode, system.direction, "system"
    end
    return resolved
end

local function CustomOrder()
    local view = Core.AccountView
    if view and type(view.GetCustomCharacterOrder) == "function" then return view:GetCustomCharacterOrder() end
    local settings = View()
    return Core.CharacterSort:NormalizeOrder(settings and settings.customCharacterOrder)
end

-- Returns a new sorted array (input untouched) and the resolution used.
function CharacterOrder:Apply(characters, pageID)
    local resolved = self:Resolve(pageID)
    local order = resolved.mode == "custom" and CustomOrder() or nil
    local currentID = Core.Characters and Core.Characters.GetCurrentID and Core.Characters:GetCurrentID() or nil
    local sorted = Core.CharacterSort:Sort(characters, resolved, currentID, order)
    return sorted, resolved
end

function CharacterOrder:ApplySystem(characters)
    return self:Apply(characters, nil)
end

function CharacterOrder:NotifyChanged(scope, reason)
    Core.Events:FireIsolated(EVENT, scope or "*", { scope = scope or "*", reason = reason })
end

function CharacterOrder:SetSystem(value)
    local view = View()
    if not view then return nil, false end
    local before = Core.CharacterSort:NormalizeSettings(view.characterSort)
    local updated = Core.CharacterSort:NormalizeSettings(value, before)
    view.characterSort = updated
    local changed = before.mode ~= updated.mode or before.direction ~= updated.direction
        or before.pinCurrent ~= updated.pinCurrent
    if changed then self:NotifyChanged("*", "system") end
    return CopySystem(updated), changed
end

function CharacterOrder:FollowSystem(pageID)
    local view = View()
    if not (view and ValidPageID(pageID)) then return nil, false end
    local before = ReadOverride(self, view, pageID)
    view.pageCharacterSorts[pageID] = nil
    if before then self:NotifyChanged(pageID, "follow") end
    return self:Resolve(pageID), before ~= nil
end

-- SetPage(pageID, { mode, direction }).  pinCurrent is ignored.  "inherit" or
-- nil means follow; a value identical to the current system order is stored
-- as follow so no invisible frozen copy of the system is ever created.
function CharacterOrder:SetPage(pageID, value)
    if not ValidPageID(pageID) or self:IsInternalPage(pageID) then return nil, false end
    if type(value) == "string" then value = { mode = value } end
    if value == nil or (type(value) == "table" and value.mode == "inherit") then return self:FollowSystem(pageID) end
    local override = self:NormalizeOverride(value)
    if not override then return nil, false end
    if SameOrder(override, self:GetSystem()) then return self:FollowSystem(pageID) end
    local view = View()
    if not view then return nil, false end
    local before = ReadOverride(self, view, pageID)
    view.pageCharacterSorts[pageID] = override
    local changed = not (before and SameOrder(before, override))
    if changed then self:NotifyChanged(pageID, "page") end
    return self:Resolve(pageID), changed
end

function CharacterOrder:ResetAllPages()
    local view = View()
    if not view then return 0 end
    local keys, count = {}, 0
    for pageID in pairs(view.pageCharacterSorts) do keys[#keys + 1] = pageID end
    for _, pageID in ipairs(keys) do
        if ReadOverride(self, view, pageID) then count = count + 1 end
        view.pageCharacterSorts[pageID] = nil
    end
    if count > 0 then self:NotifyChanged("*", "reset-all") end
    return count
end

-- Every valid override, including pages whose addon is not loaded right now.
function CharacterOrder:ListOverrides()
    local view = View()
    if not view then return {} end
    local keys, list = {}, {}
    for pageID in pairs(view.pageCharacterSorts) do keys[#keys + 1] = pageID end
    local pages = Core.AccountView and Core.AccountView._pages or {}
    local positions = {}
    for index, page in ipairs(Core.AccountView and Core.AccountView._pageOrder or {}) do positions[page.id] = index end
    for _, pageID in ipairs(keys) do
        local override = ReadOverride(self, view, pageID)
        if override then
            local page = pages[pageID]
            list[#list + 1] = {
                pageID = pageID, mode = override.mode, direction = override.direction,
                title = page and page.title or nil, registered = page ~= nil,
            }
        end
    end
    table.sort(list, function(left, right)
        local leftPosition, rightPosition = positions[left.pageID], positions[right.pageID]
        if leftPosition ~= rightPosition then
            if leftPosition == nil then return false end
            if rightPosition == nil then return true end
            return leftPosition < rightPosition
        end
        return left.pageID < right.pageID
    end)
    return list
end

-- "最近登录 ↓" / "自定义" — custom has no direction.
function CharacterOrder:FormatValue(sort)
    sort = type(sort) == "table" and sort or {}
    local labels = {
        recent = "CORE.RECENT_LOGIN", name = "CORE.CHARACTER_NAME",
        level = "CORE.CHARACTER_LEVEL", custom = "CORE.CUSTOM",
    }
    local mode = MODES[sort.mode] and sort.mode or "recent"
    local text = Core:Text(labels[mode])
    if mode == "custom" then return text end
    return text .. ((sort.direction == "asc") and " ↑" or " ↓")
end

Core.Capabilities:Register("character-order", 1)
