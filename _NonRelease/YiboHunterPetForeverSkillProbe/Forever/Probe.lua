local _, ns = ...
if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end
if select(2, UnitClass("player")) ~= "HUNTER" or ns.started then return end
ns.started = true

local frame = CreateFrame("Frame")
local registered = {}
local run
local messages = {
    en = {
        usage = "/ypsk to sample, /ypsk stop to finish.",
        saved = "Snapshot %d recorded.",
        stopped = "Recording stopped. Log out or reload to save.",
        limit = "Snapshot limit reached. Stop this recording and start a new one.",
    },
    zh = {
        usage = "/ypsk 采样，/ypsk stop 结束。",
        saved = "已采样 #%d。",
        stopped = "已结束采集。请正常退出或重载以写入存档。",
        limit = "已达到快照上限。结束本轮后可开始新一轮。",
    },
}
local locale = GetLocale()
local language = (locale == "zhCN" or locale == "zhTW") and messages.zh or messages.en

local function Say(key, ...)
    print("[YPSK] " .. language[key]:format(...))
end

local function Pack(...)
    return { n = select("#", ...), ... }
end

local function Scalar(value)
    if issecretvalue and issecretvalue(value) then return "<secret>" end
    local kind = type(value)
    if kind == "number" or kind == "boolean" or kind == "string" then return value end
end

local function Read(fn, ...)
    if type(fn) ~= "function" then return { status = "missing" } end
    local raw = Pack(pcall(fn, ...))
    if not raw[1] then return { status = "error" } end
    local result = { status = "ok", arity = raw.n - 1, values = {} }
    for index = 2, raw.n do
        result.values[index - 1] = Scalar(raw[index])
    end
    return result, raw[2]
end

local function Unit(unit)
    local data = { exists = Read(UnitExists, unit) }
    if not data.exists.values or not data.exists.values[1] then return data end
    data.name = Read(UnitName, unit)
    data.guid = Read(UnitGUID, unit)
    data.level = Read(UnitLevel, unit)
    data.family = Read(UnitCreatureFamily, unit)
    data.creatureType = Read(UnitCreatureType, unit)
    data.attackSpeed = Read(UnitAttackSpeed, unit)
    data.inCombat = Read(UnitAffectingCombat, unit)
    return data
end

local function Tooltip(fn, key)
    if type(fn) ~= "function" then return { status = "missing" } end
    local ok, raw = pcall(fn, key)
    if not ok then return { status = "error" } end
    if not raw then return { status = "empty" } end
    local data = { status = "ok", id = Scalar(raw.id), type = Scalar(raw.type), lines = {} }
    for index, line in ipairs(raw.lines or {}) do
        data.lines[index] = {
            type = Scalar(line.type), left = Scalar(line.leftText), right = Scalar(line.rightText),
        }
    end
    return data
end

local function PetBook()
    local api = C_SpellBook or {}
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
    local count = Read(api.HasPetSpells)
    local result = { count = count, rows = {}, actions = {},
        hasPetUI = Read(HasPetUI), points = Read((C_PetInfo or {}).GetPetTrainingPoints),
        loyalty = Read((C_PetInfo or {}).GetPetLoyalty) }
    local size = count.values and count.values[1]
    if bank and type(size) == "number" then
        for index = 1, size do
            local status, info = Read(api.GetSpellBookItemInfo, index, bank)
            local row = { name = Read(api.GetSpellBookItemName, index, bank), infoStatus = status.status }
            if type(info) == "table" then
                row.spellID = Scalar(info.spellID)
                row.actionID = Scalar(info.actionID)
                row.itemType = Scalar(info.itemType)
                row.subName = Scalar(info.subName)
            end
            result.rows[index] = row
        end
    end
    for index = 1, (NUM_PET_ACTION_SLOTS or 10) do
        result.actions[index] = Read(GetPetActionInfo, index)
    end
    return result
end

local function Trainer()
    local data = { shown = ClassTrainerFrame ~= nil and ClassTrainerFrame:IsShown() }
    if not data.shown then return data end
    local tooltips = C_TooltipInfo or {}
    data.kind = Read((C_Trainer or {}).GetTrainerType)
    data.count = Read(GetNumTrainerServices)
    data.selection = Read(GetTrainerSelectionIndex)
    data.filters = {}
    for _, filter in ipairs({ "available", "unavailable", "used" }) do
        data.filters[filter] = Read(GetTrainerServiceTypeFilter, filter)
    end
    if ClassTrainerTrainButton then
        data.trainEnabled = Read(ClassTrainerTrainButton.IsEnabled, ClassTrainerTrainButton)
        data.trainLabel = Read(ClassTrainerTrainButton.GetText, ClassTrainerTrainButton)
        data.disableReason = Scalar(ClassTrainerTrainButton.disableReason)
    end
    data.rows = {}
    local count = data.count.values and data.count.values[1]
    if type(count) == "number" then
        for index = 1, count do
            data.rows[index] = {
                info = Read(GetTrainerServiceInfo, index),
                cost = Read(GetTrainerServiceCost, index),
                tooltip = Tooltip(tooltips.GetTrainerService, index),
            }
        end
    end
    return data
end

-- These IDs are candidates from community data. Record both books without interpreting a false result.
local spellIDs = { 2649, 14916, 14922, 16828, 2981 }

local function Snapshot(label, quiet)
    if #run.samples >= 80 then
        if not quiet then Say("limit") end
        return
    end
    local version, build, _, interface = GetBuildInfo()
    local sample = {
        label = label, at = time(), uptime = GetTime(), eventIndex = #run.events,
        version = version, build = build, interface = interface, projectID = WOW_PROJECT_ID,
        level = UnitLevel("player"), locale = GetLocale(), zone = GetRealZoneText(),
        target = Unit("target"), pet = Unit("pet"), npc = Unit("npc"), trainer = Trainer(),
        petBook = PetBook(), known = {},
    }
    for _, id in ipairs(spellIDs) do
        sample.known[id] = {
            player = Read(IsPlayerSpell, id), legacyPlayer = Read(IsSpellKnown, id),
            legacyPet = Read(IsSpellKnown, id, true),
        }
    end
    if sample.target.exists.values and sample.target.exists.values[1] then
        sample.target.tooltip = Tooltip((C_TooltipInfo or {}).GetUnit, "target")
    end
    run.samples[#run.samples + 1] = sample
    if not quiet then Say("saved", #run.samples) end
end

local function RecordEvent(event, ...)
    if #run.events >= 1200 then
        run.dropped = run.dropped + 1
        return
    end
    local raw = Pack(...)
    local args = {}
    for index = 1, raw.n do args[index] = Scalar(raw[index]) end
    run.events[#run.events + 1] = {
        event = event, at = time(), uptime = GetTime(), args = args,
        petGUID = Scalar(UnitGUID("pet")),
    }
end

local events = {
    "PLAYER_LOGIN", "PLAYER_LOGOUT", "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED",
    "TRAINER_DESCRIPTION_UPDATE", "TRAINER_SERVICE_INFO_NAME_UPDATE", "UNIT_PET",
    "UNIT_PET_TRAINING_POINTS", "PET_UI_UPDATE", "PET_BAR_UPDATE", "PET_STABLE_UPDATE",
    "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB",
    "CHAT_MSG_SYSTEM", "UI_ERROR_MESSAGE", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
}
for _, event in ipairs(events) do registered[event] = pcall(frame.RegisterEvent, frame, event) end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        local db = YiboHunterPetForeverSkillProbeDB
        run = db and db.active and db.runs[db.active]
        if run then
            RecordEvent(event)
            Snapshot("login", true)
        end
        return
    end
    if not run then return end
    if event == "UNIT_PET" or event:match("^UNIT_SPELLCAST_") then
        local unit = ...
        if unit ~= "player" and unit ~= "pet" then return end
    end
    if event == "CHAT_MSG_SYSTEM" then
        -- Keep the native message text, without chat author and routing fields.
        RecordEvent(event, (...))
    else
        RecordEvent(event, ...)
    end
end)

SLASH_YIBOHUNTERPETFOREVERSKILLPROBE1 = "/ypsk"
SlashCmdList.YIBOHUNTERPETFOREVERSKILLPROBE = function(input)
    local command = input:match("^%s*(.-)%s*$")
    if command == "" then
        if not run then
            YiboHunterPetForeverSkillProbeDB = YiboHunterPetForeverSkillProbeDB or { runs = {} }
            local db = YiboHunterPetForeverSkillProbeDB
            run = { startedAt = time(), registration = registered, samples = {}, events = {}, dropped = 0 }
            db.runs[#db.runs + 1] = run
            db.active = #db.runs
        end
        Snapshot("manual")
    elseif command == "stop" then
        if run then
            RecordEvent("STOP")
            YiboHunterPetForeverSkillProbeDB.active = nil
            run = nil
        end
        Say("stopped")
    else
        Say("usage")
    end
end
