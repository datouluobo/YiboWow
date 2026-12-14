local addonName, ns = ...
if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end
if ns.started then return end
ns.started = true

local prefix = "[Forever Stable] "
local frame = CreateFrame("Frame")
local events = { "PET_STABLE_SHOW", "PET_STABLE_UPDATE", "PET_STABLE_CLOSED",
    "PET_INFO_UPDATE", "PET_UI_UPDATE", "UNIT_PET" }
local register = {}
local session
local stableOpen, pendingUpdate = false, nil

local function Pack(...)
    return { n = select("#", ...), ... }
end

local function Value(value)
    local kind = type(value)
    if kind == "number" or kind == "boolean" then return value end
    return kind
end

local function Describe(fields)
    local result = {}
    for key, value in pairs(fields) do
        if type(key) == "number" or type(key) == "string" then result[key] = Value(value) end
    end
    return result
end

local function Read(fn, list, ...)
    if type(fn) ~= "function" then return { status = "missing" } end
    local raw = Pack(pcall(fn, ...))
    if not raw[1] then return { status = "error" } end
    local result = { status = "ok", arity = raw.n - 1, values = {} }
    for index = 2, raw.n do
        local value = raw[index]
        if type(value) ~= "table" then
            result.values[index - 1] = Value(value)
        elseif list then
            local rows = {}
            for key, row in pairs(value) do
                rows[#rows + 1] = { key = Value(key),
                    value = type(row) == "table" and Describe(row) or Value(row) }
            end
            result.values[index - 1] = rows
        else
            result.values[index - 1] = Describe(value)
        end
    end
    return result
end

local function CountAPIs(api)
    return {
        legacySlots = Read(_G.GetNumStableSlots),
        active = Read(api.GetNumActivePets),
        stable = Read(api.GetNumStablePets),
        atStable = Read(api.IsAtStableMaster),
        bonusAvailable = Read(api.IsBonusPetSlotAvailable),
    }
end

local function Append(list, item, limit)
    list[#list + 1] = item
    if #list > limit then table.remove(list, 1) end
end

local function Capture(trigger, uiCount)
    if not session then return end
    local _, class = UnitClass("player")
    if class ~= "HUNTER" then
        if trigger == "manual" then print(prefix .. "Hunter required / 请使用猎人角色采样") end
        return
    end
    local api = _G.C_StableInfo or {}
    local playerInfo = _G.C_PlayerInfo or {}
    local constants = _G.Constants and Constants.PetConsts_PostCata or {}
    local before = CountAPIs(api)
    local activeSlots, stableSlots, pages = NUM_PET_ACTIVE_SLOTS, NUM_PET_STABLE_SLOTS, NUM_PET_STABLE_PAGES
    local modernBound = constants.NUM_PET_SLOTS_HUNTER
    local legacyBound = type(activeSlots) == "number" and type(stableSlots) == "number"
        and type(pages) == "number" and activeSlots + stableSlots * pages or nil
    local purchased = before.legacySlots.values and before.legacySlots.values[1]
    local extra = constants.EXTRA_PET_STABLE_SLOT
    local extraIndex = type(extra) == "number" and extra + 1 or 0
    local reportedBound = math.max(modernBound or 0, legacyBound or 0,
        type(purchased) == "number" and purchased or 0, extraIndex)
    -- Include slot zero and a few indices beyond classic purchased slots to expose boundary behavior.
    local last = math.min(300, math.max(10, reportedBound))
    local sample = {
        at = time(), trigger = trigger, eventSequence = session.eventSequence, stableOpen = stableOpen,
        nativeFrame = StableFrame and Read(StableFrame.IsShown, false, StableFrame) or { status = "missing" },
        uiCount = uiCount, before = before, class = class, slots = {}, lastIndex = last,
        bounds = { activeSlots = activeSlots, stableSlots = stableSlots, pages = pages,
            modernBound = modernBound, extraIndex = extraIndex > 0 and extraIndex or nil,
            reportedBound = reportedBound, capped = reportedBound > last },
        activeList = Read(api.GetActivePetList, true), stableList = Read(api.GetStabledPetList, true),
        legacyCurrentPet = Read(_G.HasPetUI),
        coverage = "unverified",
    }
    local readers = {
        legacy = _G.GetStablePetInfo,
        modern = api.GetStablePetInfo,
        display = playerInfo.GetPetStableCreatureDisplayInfoID,
    }
    sample.readers = {}
    for _, name in ipairs({ "legacy", "modern", "display" }) do
        sample.readers[name] = type(readers[name]) == "function"
    end
    for slot = 0, last do
        local result = {}
        for name, info in pairs(readers) do result[name] = Read(info, false, slot) end
        sample.slots[slot] = result
    end
    sample.after = CountAPIs(api)
    Append(session.samples, sample, 24)
    session.latest = sample
    if trigger == "manual" then
        print(prefix .. string.format("Saved in memory / 已采样 #%d, slots 0–%d, %s",
            #session.samples, last, stableOpen and "open event seen" or "no open event"))
    end
end

frame:SetScript("OnEvent", function(self, event, unit)
    if event == "ADDON_LOADED" then
        if unit ~= addonName then return end
        self:UnregisterEvent(event)
        local db = YiboBeastPathsForeverStableProbeDB
        if db == nil then
            db = { schema = 1, sessions = {} }
            YiboBeastPathsForeverStableProbeDB = db
        end
        if type(db) ~= "table" or db.schema ~= 1 or type(db.sessions) ~= "table" then
            print(prefix .. "Unknown probe data format / 探针存档版本未知")
            return
        end
        session = { at = time(), build = { GetBuildInfo() }, project = WOW_PROJECT_ID,
            camelot = WOW_PROJECT_CAMELOT, locale = GetLocale(), events = {}, samples = {},
            registrations = register, eventSequence = 0 }
        Append(db.sessions, session, 8)
        self:RegisterEvent("PLAYER_LOGIN")
        for _, name in ipairs(events) do
            register[name] = pcall(self.RegisterEvent, self, name)
        end
        SLASH_YIBOBEASTPATHSFOREVERSTABLEPROBE1 = "/stbl"
        SlashCmdList.YIBOBEASTPATHSFOREVERSTABLEPROBE = function(message)
            local input = message:match("^%s*(.-)%s*$")
            if input ~= "" and not input:match("^%d+$") then
                print(prefix .. "/stbl [visible pet count / 界面显示的宠物数量]")
                return
            end
            Capture("manual", tonumber(input))
        end
        return
    end
    if event == "UNIT_PET" and unit ~= "player" then return end
    session.eventSequence = session.eventSequence + 1
    Append(session.events, { sequence = session.eventSequence, at = GetTime(), name = event }, 120)
    if event == "PET_STABLE_SHOW" then
        stableOpen = true
        Capture(event)
    elseif event == "PET_STABLE_CLOSED" then
        stableOpen, pendingUpdate = false, nil
        Capture(event)
    elseif event == "PET_STABLE_UPDATE" and stableOpen then
        if pendingUpdate then return end
        local token = session.eventSequence
        pendingUpdate = token
        C_Timer.After(0.5, function()
            if pendingUpdate ~= token then return end
            pendingUpdate = nil
            Capture("PET_STABLE_UPDATE+0.5s")
        end)
    elseif event == "PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        Capture(event)
    end
end)
frame:RegisterEvent("ADDON_LOADED")
