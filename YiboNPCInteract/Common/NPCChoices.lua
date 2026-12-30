local YQB = _G.YNI

-- Per-NPC option priority and gossip option reading (product plan §3.4,
-- §4, C8).
--
--   db.npcChoices[npcKey] = { list = { { kind = "option" | "turnIn" |
--       "accept" | "turnInAll" | "acceptAll", optionID, optionText,
--       optionType, questID, savedAt }, ... } }
--
-- An ordered list of at most MAX_PRIORITY entries per NPC (选项优先级,
-- 2026-12-02, replacing the single per-NPC choice), account-wide, keyed like
-- the NPC catalog (npc:<id> / obj:<id>; players and unknown GUID kinds are
-- never saved).  The old single-choice shape (the entry itself stored under
-- the key) is read as a one-element list and migrated by Common/Store.lua.
-- Automation (Common/AutoQuest.lua) and the NPC panel both read the gossip
-- options through this file, from YQB.NativeQuestAPI.
local Choices = {}
YQB.NPCChoices = Choices

-- ---------------------------------------------------------------------------
-- Option classification
-- ---------------------------------------------------------------------------
-- Services are identified by the option icon (file ID or texture path) or
-- the legacy option type string.  Evidence (plan §5 step 5):
--   * 132060 = merchant, 132050 = banker, 132053 = plain gossip:
--     DialogueUI Code/GossipData/GossipData_Icon.lua:12,14,18 (Classic).
--     Those IDs are the files Interface\GossipFrame\VendorGossipIcon,
--     BankerGossipIcon and GossipGossipIcon that older clients report as
--     texture paths.
--   * Type strings "vendor" / "banker" / "gossip" of GetGossipOptions():
--     NDui Plugins/QuickQuest.lua:205-211 (autoGossipTypes).
--   * Trainer (2026-12-02): icon 132058, DialogueUI GossipData_Icon.lua:13
--     ("--Trainer"); type string "trainer", NDui QuickQuest.lua:210.
--   * Flight master: type string "taxi", NDui QuickQuest.lua:206.  No local
--     source names its icon file ID, so the icon is not mapped (an option
--     reported by icon only stays "other" until verified in the client).
--   * Innkeeper: icon 132052, DialogueUI GossipData_Icon.lua:45
--     (GossipIcon[132052] = GossipIcon["Inn"]); texture path
--     interface/gossipframe/bindergossipicon, !Pig Chat/QuickChat_Record.lua:121.
--     Legacy type string "binder": warcraft.wiki.gg API_GetGossipOptions
--     (type list "banker, battlemaster, binder, gossip, ..., taxi, trainer,
--     unlearn, vendor"); no installed addon names it.
--   * DialogueUI UITemplates.lua:402 notes Classic trainers may report the
--     plain gossip icon 132053; such an option reads as 对话.
--   * Weapon master (2026-12-02, MoP 吴平 <武器大师> reported as 其它服务):
--     no installed source (DialogueUI GossipData/*, UITemplates, NDui
--     QuickQuest, Leatrix Plus, !Pig, Questie) names a weapon-master gossip
--     icon ID, texture path or type string, nor any trainer icon besides
--     132058.  Not mapped; `/yni debug` prints every option's raw
--     gossipOptionID / icon / type / flags / status / overrideIconID so the
--     client value can be reported and added to ICON_TYPES below.
--     (DialogueUI GossipData_ShowUI.lua:42-44 detects trainers by the NPC
--     cursor type, not the option, so it is no option evidence.)
-- Anything else is "other" (其它服务) and never opened by 服务直达.  A
-- flagged option (quest gossip, flags ~= 0), a non-available status, a spell
-- or rewards make an option "other" as well: conservative, unverified
-- shapes are never treated as a shop or a bank.
--
-- To extend: add a client-verified icon file ID (number) or lower-case
-- texture path (backslashes, no .blp) to ICON_TYPES, or a type string to
-- TYPE_STRINGS, mapped to one of the kinds above.  Both tables are exposed
-- as Choices.ICON_TYPES / Choices.TYPE_STRINGS and read on every call.
local ICON_TYPES = {
    [132060] = "vendor", [132050] = "banker", [132053] = "gossip",
    [132058] = "trainer", [132052] = "binder",
    -- Flight master: Forever client 1.60.1, user /yni debug capture 2026-12-02
    -- (NPC 352, 「我需要空运服务。」 gossipOptionID=96455 icon=132057 type=nil).
    [132057] = "taxi",
    -- MoP Auctioneer Fitch (NPC 8719, gossip option 113771) reported this icon without a type.
    [528409] = "auction",
    ["interface\\gossipframe\\vendorgossipicon"] = "vendor",
    ["interface\\gossipframe\\bankergossipicon"] = "banker",
    ["interface\\gossipframe\\gossipgossipicon"] = "gossip",
    ["interface\\gossipframe\\bindergossipicon"] = "binder",
}
local TYPE_STRINGS = { vendor = "vendor", banker = "banker", gossip = "gossip", trainer = "trainer", taxi = "taxi", binder = "binder" }
Choices.ICON_TYPES, Choices.TYPE_STRINGS = ICON_TYPES, TYPE_STRINGS
-- 服务直达 opens these (plan §3.4): only the window, never learn / reset /
-- flight path / bind calls or their confirmations.
Choices.SERVICE_TYPES = { "vendor", "banker", "auction", "trainer", "taxi", "binder" }
Choices.SERVICES = {}
for _, kind in ipairs(Choices.SERVICE_TYPES) do Choices.SERVICES[kind] = true end
Choices.TYPE_LABEL_KEYS = {
    gossip = "NPC.OPTION_TYPE_GOSSIP", vendor = "NPC.OPTION_TYPE_VENDOR",
    banker = "NPC.OPTION_TYPE_BANKER", trainer = "NPC.OPTION_TYPE_TRAINER",
    auction = "NPC.OPTION_TYPE_AUCTION", taxi = "NPC.OPTION_TYPE_TAXI",
    binder = "NPC.OPTION_TYPE_BINDER", other = "NPC.OPTION_TYPE_OTHER",
}

local function IconType(icon)
    if type(icon) == "number" then return ICON_TYPES[icon] end
    if type(icon) == "string" and icon ~= "" then
        local path = icon:lower():gsub("/", "\\"):gsub("%.blp$", "")
        return ICON_TYPES[path] or ICON_TYPES[tonumber(path) or 0]
    end
end

local function Plain(option)
    if type(option.flags) == "number" and option.flags ~= 0 then return false end
    if type(option.status) == "number" and option.status ~= 0 then return false end
    if type(option.spellID) == "number" and option.spellID > 0 then return false end
    if type(option.rewards) == "table" and #option.rewards > 0 then return false end
    return true
end

-- Returns a service kind, "gossip" or "other".
function Choices.Classify(option)
    if type(option) ~= "table" then return "other" end
    local kind = TYPE_STRINGS[type(option.type) == "string" and option.type:lower() or ""]
    local icon = IconType(option.icon)
    -- Icon and type must not disagree; an override icon must agree too.
    if kind and icon and kind ~= icon then return "other" end
    kind = kind or icon
    if not kind then return "other" end
    local override = option.overrideIconID
    if override ~= nil and override ~= 0 and override ~= option.icon and IconType(override) ~= kind then return "other" end
    if kind ~= "gossip" and not Plain(option) then return "other" end
    return kind
end

-- ---------------------------------------------------------------------------
-- Reading the menu
-- ---------------------------------------------------------------------------

local function Native(name)
    local api = YQB.NativeQuestAPI
    return type(api) == "table" and type(api[name]) == "function" and api[name] or nil
end

-- The gossip options as the client shows them (unfiltered), each
-- { id = gossipOptionID?, text, type, index, legacy, autoDialogue }; nil when unreadable.
-- C_GossipInfo.GetOptions is preferred; the legacy GetGossipOptions()
-- (text, type pairs) is the fallback.
function Choices.ReadOptions()
    local getOptions = Native("GetGossipOptions")
    if getOptions then
        local ok, list = pcall(getOptions)
        if not ok or type(list) ~= "table" then return nil end
        local result = {}
        for k, value in pairs(list) do
            if type(k) ~= "number" or k < 1 or k > #list or k % 1 ~= 0 or type(value) ~= "table" then return nil end
        end
        for position, option in ipairs(list) do
            if type(option) == "table" then
                local id = tonumber(option.gossipOptionID)
                local kind = Choices.Classify(option)
                result[#result + 1] = {
                    id = id and id > 0 and id or nil,
                    text = type(option.name) == "string" and option.name or "",
                    type = kind,
                    unsafe = (option.cost or 0) ~= 0 or (option.money or 0) ~= 0 or option.confirmation
                        or option.requiresConfirmation or option.confirmationText or option.isCoded or option.isDisabled,
                    autoDialogue = kind == "gossip" and Plain(option),
                    index = tonumber(option.orderIndex) or position,
                    -- Client values as reported, for the /yni debug trace.
                    raw = { id = option.gossipOptionID, icon = option.icon, type = option.type, flags = option.flags,
                        status = option.status, overrideIconID = option.overrideIconID },
                }
            end
        end
        if #result ~= #list then return nil end
        return result
    end
    local legacy = Native("LegacyGetGossipOptions")
    if not legacy then return nil end
    local values = { pcall(legacy) }
    if not values[1] then return nil end
    local result = {}
    for position = 2, #values, 2 do
        local text, rawType = values[position], values[position + 1]
        local kind = Choices.Classify({ type = rawType })
        result[#result + 1] = {
            text = type(text) == "string" and text or "",
            type = kind,
            autoDialogue = kind == "gossip",
            index = position / 2, legacy = true,
            raw = { type = rawType },
        }
    end
    return result
end

-- Selects one option: C_GossipInfo.SelectOption(gossipOptionID), or the
-- legacy SelectGossipOption(index) for options read from GetGossipOptions.
-- Never passes a confirmation; returns true when the call was made.
function Choices.SelectOption(option)
    if type(option) ~= "table" then return false end
    local fn, argument
    if option.legacy then
        fn, argument = Native("LegacySelectGossipOption"), option.index
    elseif option.id then
        fn, argument = Native("SelectGossipOption"), option.id
    end
    if not (fn and argument) then return false end
    local ok, result = pcall(fn, argument)
    return ok and result ~= false
end

-- ---------------------------------------------------------------------------
-- Saved priority lists
-- ---------------------------------------------------------------------------

-- turnInAll / acceptAll (2026-12-05, unified automation priority): the
-- quest step as a whole for this NPC (交付任务 / 接取任务), so a per-NPC list
-- can rank quest handling against its options and services, e.g.
-- "1 商店, 2 交付任务".  They carry no quest ID.
local KINDS = { option = true, turnIn = true, accept = true, turnInAll = true, acceptAll = true }
local QUEST_STEPS = { turnInAll = "turnIn", acceptAll = "accept" }
Choices.MAX_PRIORITY = 5

-- "turnIn" / "accept" for a quest-step entry kind, otherwise nil.
function Choices.QuestStep(kind)
    return QUEST_STEPS[kind]
end

local function Store()
    local db = YQB.GetDatabase()
    if type(db.npcChoices) ~= "table" then db.npcChoices = {} end
    return db.npcChoices
end

local function Valid(choice)
    if type(choice) ~= "table" or not KINDS[choice.kind] then return nil end
    if choice.kind == "option" then
        if not (tonumber(choice.optionID) or (type(choice.optionText) == "string" and choice.optionText ~= "")) then return nil end
    elseif QUEST_STEPS[choice.kind] then
        return choice
    elseif not tonumber(choice.questID) then
        return nil
    end
    return choice
end

-- The stored record for a key in the current shape; an old single choice
-- becomes a one-element list (also done once at load by Common/Store.lua).
function Choices.Normalize(value)
    if type(value) ~= "table" then return nil end
    if type(value.list) == "table" then return value end
    if value.kind ~= nil then return { list = { value } } end
    return nil
end

local function Record(key, create)
    local store = Store()
    local record = Choices.Normalize(store[key])
    if record ~= store[key] then store[key] = record end
    if not record and create then
        record = { list = {} }
        store[key] = record
    end
    return record
end

-- The valid entries of a key's priority list, in rank order (rank = index).
function Choices.GetList(key)
    local result = {}
    if type(key) ~= "string" then return result end
    local record = Record(key, false)
    for _, entry in ipairs(record and record.list or {}) do
        if Valid(entry) then result[#result + 1] = entry end
    end
    return result
end

local function Changed()
    YQB.PersistDB()
    YQB.NotifyCorePageChanged()
end

function Choices.Path(key)
    local record = key and Record(key, false)
    return record and record.path
end

function Choices.SavePath(key, steps)
    if not key or #steps < 2 or #steps > 5 then return false end
    local record = Record(key, true)
    record.path = { steps = steps }
    Changed()
    return true
end

local latest, automatic
function Choices.SetDisabled(key, entry, disabled)
    if entry and entry.kind == "automatic" and entry.key == key then
        local record = Record(key, true)
        record.muted = record.muted or {}
        if disabled then
            record.muted[entry.optionType] = entry
            entry.disabled = true
        else
            record.muted[entry.optionType] = nil
            entry.disabled = false
            if not next(record.muted) then
                record.muted = nil
                if not record.path and #record.list == 0 then Store()[key] = nil end
            end
        end
        Changed()
        return true
    end
    local found = Choices.Path(key) == entry
    for _, item in ipairs(Choices.GetList(key)) do
        if item == entry then found = true end
    end
    if not entry or not found then return false end
    entry.disabled = disabled == true
    Changed()
    return true
end

function Choices.Move(key, rank, delta)
    local list = Choices.GetList(key)
    if (delta ~= 1 and delta ~= -1) or not list[rank] or not list[rank + delta] then return false end
    list[rank], list[rank + delta] = list[rank + delta], list[rank]
    Record(key, false).list = list
    Changed()
    return true
end

-- The latest successful selection is session-only. Keep the entry identity
-- rather than a rank that could point to a different action after a move.
function Choices.AutomaticHit(key, option)
    if not key then return end
    automatic = { key = key, kind = "automatic", optionText = option.text, optionType = option.type }
    Choices.Hit(key, automatic)
end

function Choices.AutomaticDisabled(key, kind)
    local record = key and Record(key, false)
    return record and record.muted and record.muted[kind] ~= nil
end

function Choices.Hit(key, entry)
    latest = entry
    if entry ~= automatic then automatic = nil end
    local npc = YQB.NPCInteraction.GetNPC()
    local record = Record(key, false)
    if npc and npc.key == key then
        if record then record.name = npc.name end
        if automatic then automatic.name = npc.name end
    end
    YQB.NotifyCorePageChanged(true)
end

function Choices.Overview()
    local keys, rows = {}, {}
    for key in pairs(Store()) do
        if type(key) == "string" then keys[#keys + 1] = key end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local record, list = Record(key, false), Choices.GetList(key)
        local catalog = YQB.NPCCatalog.Get(key)
        local name = record and record.name or catalog and catalog.name
        local function Add(entry, rank)
            local row = { key = key, name = name, rank = rank, entry = entry, count = #list, recent = latest == entry }
            if row.recent then table.insert(rows, 1, row) else rows[#rows + 1] = row end
        end
        if record and type(record.path) == "table" then Add(record.path) end
        for rank, entry in ipairs(list) do Add(entry, rank) end
        if record and type(record.muted) == "table" then
            for _, entry in pairs(record.muted) do if entry ~= automatic then Add(entry) end end
        end
    end
    if automatic then
        table.insert(rows, 1, { key = automatic.key, name = automatic.name, entry = automatic, recent = true })
    end
    return rows
end

-- Whether two saved entries name the same action.
local function Same(a, b)
    if a.kind ~= b.kind then return false end
    if QUEST_STEPS[a.kind] then return true end
    if a.kind ~= "option" then return tonumber(a.questID) == tonumber(b.questID) end
    local ia, ib = tonumber(a.optionID), tonumber(b.optionID)
    if ia and ib then return ia == ib end
    return a.optionText == b.optionText and a.optionType == b.optionType
end

-- choice: { kind = "option", option = <ReadOptions entry> },
-- { kind = "turnIn" | "accept", questID } or { kind = "turnInAll" | "acceptAll" }.
local function Entry(choice)
    if type(choice) ~= "table" then return nil end
    local entry
    if choice.kind == "option" and type(choice.option) == "table" then
        local option = choice.option
        entry = { kind = "option", optionID = option.id, optionText = option.text, optionType = option.type }
    elseif (choice.kind == "turnIn" or choice.kind == "accept") and tonumber(choice.questID) then
        entry = { kind = choice.kind, questID = tonumber(choice.questID) }
    elseif QUEST_STEPS[choice.kind] then
        entry = { kind = choice.kind }
    end
    return Valid(entry)
end

-- Rank of the entry naming this choice in the key's list, or nil.
function Choices.RankOf(key, choice)
    local wanted = Entry(choice)
    if not wanted then return nil end
    for rank, entry in ipairs(Choices.GetList(key)) do
        if Same(entry, wanted) then return rank end
    end
end

-- Appends a choice at the end of the key's list.  Returns true on success;
-- false plus "full" / "duplicate" / "invalid" otherwise.
function Choices.Add(key, choice)
    if type(key) ~= "string" then return false, "invalid" end
    local entry = Entry(choice)
    if not entry then return false, "invalid" end
    if Choices.RankOf(key, choice) then return false, "duplicate" end
    local list = Choices.GetList(key)
    if #list >= Choices.MAX_PRIORITY then return false, "full" end
    entry.savedAt = type(time) == "function" and time() or 0
    list[#list + 1] = entry
    local record, npc = Record(key, true), YQB.NPCInteraction.GetNPC()
    record.list = list
    if npc and npc.key == key then record.name = npc.name end
    Changed()
    return true
end

-- Removes the entry at a rank; later ranks move up.  An emptied list
-- removes the key.
function Choices.RemoveAt(key, rank)
    local list = Choices.GetList(key)
    rank = tonumber(rank)
    if not (rank and list[rank]) then return false end
    table.remove(list, rank)
    if #list == 0 and not Choices.Path(key) and not Record(key, false).muted then Store()[key] = nil else Record(key, true).list = list end
    Changed()
    return true
end

function Choices.IsFull(key)
    return #Choices.GetList(key) >= Choices.MAX_PRIORITY
end

function Choices.Clear(key)
    if type(key) ~= "string" or Store()[key] == nil then return false end
    Store()[key] = nil
    if automatic and automatic.key == key then latest, automatic = nil, nil end
    Changed()
    return true
end

function Choices.ClearAll()
    latest, automatic = nil, nil
    YQB.GetDatabase().npcChoices = {}
    Changed()
end

-- Number of NPCs with a saved priority list.
function Choices.Count()
    local count = 0
    for key in pairs(Store()) do
        local record = Record(key, false)
        if record and (record.path or record.muted or #Choices.GetList(key) > 0) then count = count + 1 end
    end
    return count
end

-- Whether a saved option choice names this option: the gossipOptionID when
-- both sides have one, otherwise option type + text.
function Choices.Names(choice, option)
    if not (type(choice) == "table" and choice.kind == "option" and type(option) == "table") then return false end
    local id = tonumber(choice.optionID)
    if id and option.id then return option.id == id end
    return option.text == choice.optionText and option.type == choice.optionType
end

-- The options of this menu that the saved choice names.
function Choices.MatchOptions(choice, options)
    local found = {}
    for _, option in ipairs(options or {}) do
        if Choices.Names(choice, option) then found[#found + 1] = option end
    end
    return found
end
