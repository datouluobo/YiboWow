local name, Addon = ...
Addon.VERSION = "0.1.0"
Addon.REQUIRED_CORE_API = 16
if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT or Addon.frame then return end
local T = Addon.Text
local icon = "Interface\\AddOns\\YiboTodo\\Media\\YiboTodoIcon"
local capabilities = {
    localization = 1, characters = 1, events = 1, ["character-name-format"] = 1,
    ["character-identity"] = 1, ["level-filter"] = 1, ["account-character-admission"] = 1,
    ["character-cleanup"] = 2, ["data-domains"] = 1, ["profession-profile"] = 1,
    ["account-view"] = 2, ["account-entry"] = 2, ["account-surface-budget"] = 2,
    ["basic-input"] = 1, ["pixel-line"] = 1, ["business-providers"] = 1, ["settings-workbench"] = 2,
}
local function Settings(parent, context)
    local panel = parent.todoSettings
    if not panel then
        panel = context.createSection(parent, T("title"), parent:GetWidth(), 112)
        panel:SetPoint("TOPLEFT")
        parent.todoSettings = panel
        for i, key in ipairs({ "alerts", "capture" }) do
            local check = context.createCheckbox(panel, T(key))
            check:SetPoint("TOPLEFT", 12, -36 - (i - 1) * 32)
            check:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
            check:SetScript("OnClick", function(control)
                Addon.db[key] = not control:GetChecked()
                control:SetChecked(Addon.db[key])
                Addon.Changed()
            end)
            panel[key] = check
        end
    end
    panel:SetWidth(parent:GetWidth())
    panel:Show()
    panel.alerts:SetChecked(Addon.db.alerts ~= false)
    panel.capture:SetChecked(Addon.db.capture ~= false)
    return 112
end
local function Schedule()
    local now, earliest = time(), nil
    for _, p in ipairs(Addon.db.plans) do
        if p.mode ~= "once" then
            for _, last in pairs(p.done) do
                local at = Addon.NextBoundary(p, last)
                if at > now and (not earliest or at < earliest) then earliest = at end
            end
        end
    end
    if Addon.timer then Addon.timer:Cancel(); Addon.timer = nil end
    if earliest and C_Timer and C_Timer.NewTimer then
        Addon.timer = C_Timer.NewTimer(earliest - now + 0.2, function()
            Addon.timer = nil
            Addon.Changed()
        end)
    end
end
function Addon.Changed()
    Schedule()
    Addon.core.AccountView:NotifyPageChanged("todo")
    if Addon.ref then
        Addon.core.Contracts:NotifyChanged(name, Addon.ref, { interestIDs = { Addon.interest }, reason = "todo-changed" })
    end
end
local function Register(core)
    local ok, err = core:RegisterAddon(name, { version = Addon.VERSION, requiredAPI = Addon.REQUIRED_CORE_API })
    if not ok then return nil, err end
    ok, err = core.CharacterCleanup:RegisterOwner(name, {
        Inspect = function(c) return { hasData = Addon.CharacterData(c.id), label = T("title") } end,
        Delete = function(c) Addon.CharacterData(c.id, true); return true end,
    })
    if not ok then return nil, err end
    ok, err = core.AccountView:RegisterPage(name, {
        id = "todo", title = T("title"), icon = icon, defaultEnabled = true, previewEnabled = true,
        characterFilter = {
            defaultExpression = "",
            GetExpression = function() return Addon.db.levelExpr or "" end,
            SetExpression = function(value)
                local ok, normalized = core.LevelFilter:Validate(value)
                if not ok then return false, T("invalid") end
                Addon.db.levelExpr = normalized
                Addon.Changed()
                return true
            end,
        },
        Create = Addon.Create, Refresh = Addon.Refresh, GetSurfaceMetrics = Addon.Metrics,
        settings = { title = T("title"), CreateSettingsPanel = Settings },
        HasCharacterSnapshot = function(c)
            if Addon.db.samples[c.id] then return true end
            for _, p in ipairs(Addon.db.plans) do if Addon.Eligible(p, c) then return true end end
            return false
        end,
        GetEligibleCharacters = function(characters) return characters end,
    })
    if not ok then return nil, err end
    ok, err = core.Entry:RegisterBusinessEntry(name, { id = "ytd", brokerName = name, pageID = "todo",
        text = T("title"), icon = icon, defaultChannels = { minimap = false, broker = false, builtinBar = false } })
    if not ok then core.AccountView:UnregisterPage("todo"); return nil, err end
    Addon.ref, err = core.Contracts:Register(name, Addon.Provider())
    if not Addon.ref then return nil, err end
    core.Events:Register("DATA_DOMAIN_UPDATED", Addon, function(_, payload)
        if payload.domainID == "professions" then Addon.Changed() end
    end)
    core.Events:Register("CHARACTER_ID_CHANGED", Addon, function(_, oldID, newID)
        if oldID and newID and oldID ~= newID then Addon.CharacterData(oldID, true, newID) end
    end)
    return true
end
local function Initialize()
    local core = _G.YiboCore
    local ready = core and core.IsInitialized and core:IsInitialized() and core.CheckAPIVersion
        and core:CheckAPIVersion(Addon.REQUIRED_CORE_API) and core.HasCapability
    for key, version in pairs(capabilities) do ready = ready and core:HasCapability(key, version) end
    if not ready then
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(name .. " · YiboCore API >= " .. Addon.REQUIRED_CORE_API) end
        return
    end
    Addon.core = core
    Addon.RegisterLocale(core)
    local db = _G.YiboTodoForeverDB
    if db == nil or (type(db) == "table" and not next(db)) then
        db = { schema = 1, serial = 0, plans = {}, samples = {} }
    end
    if type(db) ~= "table" or db.schema ~= 1 or type(db.serial) ~= "number"
        or type(db.plans) ~= "table" or type(db.samples) ~= "table" then
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(T("failed", "YiboTodoForeverDB")) end
        return
    end
    Addon.db = db
    local ok, err = Register(core)
    if not ok then
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(T("failed", tostring(err))) end
        return
    end
    _G.YiboTodoForeverDB = Addon.db
    SLASH_YIBOTODO1 = "/ytd"
    SlashCmdList.YIBOTODO = function() core.AccountView:Toggle("todo") end
    Addon.ready = true
    Schedule()
    for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
        "TRADE_SKILL_CLOSE", "PLAYER_LEAVING_WORLD", "SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP" }) do
        Addon.frame:RegisterEvent(event)
    end
end
local frame = CreateFrame("Frame")
Addon.frame = frame
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGIN" then
        if not Addon.ready then Initialize() end
        if Addon.ready then self:UnregisterEvent(event) end
        return
    end
    if event == "TRADE_SKILL_CLOSE" or event == "PLAYER_LEAVING_WORLD" then Addon.open = false; return end
    if event == "TRADE_SKILL_SHOW" then Addon.open = true end
    if event == "PLAYER_LEVEL_UP" or event == "SKILL_LINES_CHANGED" then Addon.Changed() end
    if Addon.open and not Addon.queued then
        Addon.queued = true
        C_Timer.After(0.5, function()
            Addon.queued = false
            if Addon.db.capture ~= false then Addon.Scan() end
        end)
    end
end)
