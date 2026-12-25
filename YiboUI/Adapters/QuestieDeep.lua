-- Questie tracker deep skin (method: overlay). Verified against Questie 12.22.0
-- (Questie_Forever.toc, Interface 16001). Independent of the config adapter
-- "questie": works with or without it, never writes Questie's settings.
--
-- Evidence (Questie/Modules/Tracker/...):
--   QuestieTracker.lua:1057  QuestieTracker:UpdateFormatting(): runs at the end of every layout
--                            (:997 collapsed tracker, :1037 full layout) and from Questie's own options;
--                            it hides unused lines (LinePool/TrackerLinePool.lua:237) and refreshes the
--                            header (TrackerHeaderFrame.lua:185) before returning. Post-hooked: restyle pass.
--   LinePool/TrackerLinePool.lua:425  TrackerLinePool.UpdateQuestLines(questId, quest): combat-safe
--                            text-only objective update (QuestieTracker.lua:1561-1566). Post-hooked so the
--                            progress bars follow counts in combat.
--   LinePool/TrackerLinePool.lua:213  GetLine(i): the pooled line frames (250, :37) are reused for any mode
--                            on every layout (:75 ResetLinesForChange, :237 HideUnusedLines hides the rest and
--                            clears mode/Quest/Objective). Each pass walks the whole pool and styles every line
--                            from its current mode and data only, so a reused or hidden line never keeps an
--                            overlay of the quest it showed before.
--   LinePool/LineBuilder.lua:51,112,206  AddHeader / AddTitle / AddObjective set line.mode ("zone",
--                            "quest", "objective"), line.Quest and line.Objective (quest objective table
--                            with Collected / Needed, TrackerData.lua:299-306); completion / timer lines
--                            carry no objective.
--   LinePool/LineBuilder.lua:71,74  zone text is wrapped in |cFFC0C0C0: SetTextColor cannot override it,
--                            so zone headers are dimmed with label alpha (Questie never sets label alpha).
--   Sections/QuestSection.lua:267   completion test used for the check tag.
--   TrackerHeaderFrame.lua:40-49,113,180  header icon button (questieIcon) with its texture; the accent dot
--                            takes the icon's place, the button keeps its clicks and Questie's fader.
-- Skipped (Docs/05): level column (TrackerData.lua:271-288 prints the level inside the coloured title text),
-- right-aligned objective counts and objective colours (inline colour codes in Questie's text), zone letter
-- spacing (not possible on a FontString).
local Addon = _G.YiboUI
local Registry = Addon.Registry

local Adapter = {
    id = "questie-deep", addon = "Questie", nameKey = "ADAPTER.QUESTIE_DEEP", method = "overlay",
    verified = "12.22.0", lines = {},
}

local NEEDS = {
    QuestieTracker = { "UpdateFormatting" },
    TrackerLinePool = { "GetLine", "UpdateQuestLines" },
    TrackerHeaderFrame = { "Update" },
}

-- ImportModule creates an empty module for an unknown name, so a renamed
-- module is looked up in the loader's module list first.
local function Module(name)
    local loader = _G.QuestieLoader
    if type(loader) ~= "table" or type(loader.ImportModule) ~= "function" then return nil end
    if type(loader._modules) == "table" and loader._modules[name] == nil then return nil end
    return loader:ImportModule(name)
end

function Adapter:Detect()
    if not Addon.IsAddOnLoaded("Questie") then return "absent" end
    if type(hooksecurefunc) ~= "function" or type(CreateFrame) ~= "function" then return "outdated" end
    for name, functions in pairs(NEEDS) do
        local module = Module(name)
        if type(module) ~= "table" then return "outdated" end
        for _, key in ipairs(functions) do
            if type(module[key]) ~= "function" then return "outdated" end
        end
    end
    return "ok"
end

function Adapter:Touches()
    return { "TOUCH.QUESTIE_DEEP_HEADER", "TOUCH.QUESTIE_DEEP_ZONES", "TOUCH.QUESTIE_DEEP_DONE",
        "TOUCH.QUESTIE_DEEP_PROGRESS", "TOUCH.OVERLAY_RUNTIME" }
end

local function SetColor(region, color, alpha)
    region:SetVertexColor(color[1], color[2], color[3], alpha or color[4] or 1)
end

local function IsComplete(quest)
    if type(quest) ~= "table" or type(quest.IsComplete) ~= "function" then return false end
    local complete = quest:IsComplete()
    return complete == 1 or (complete ~= -1 and quest.isComplete == true)
end

-- Numeric n/m objectives only: Questie's data must carry the counts and the
-- shown text must print them.
local function Progress(objective, text)
    if type(objective) ~= "table" then return nil end
    local needed, collected = objective.Needed, objective.Collected
    if type(needed) ~= "number" or type(collected) ~= "number" or needed <= 0 then return nil end
    if type(text) ~= "string" or not text:find("%d+%s*/%s*%d+") then return nil end
    return math.max(0, math.min(collected, needed)), needed
end

-- Objective lines are label height + 1 (LineBuilder.lua:228); the bar covers
-- the label's last pixel and that gap, so it never reaches the next line.
local function NewBar(line, style)
    local bar = CreateFrame("StatusBar", nil, line)
    bar:SetPoint("TOPLEFT", line.label, "BOTTOMLEFT", 0, 1)
    bar:SetPoint("TOPRIGHT", line.label, "BOTTOMRIGHT", 0, 1)
    bar:SetHeight(style.deep.progressHeight)
    bar:SetStatusBarTexture(Addon.Media:Fetch("statusbarFlat"))
    local accent = style.colors.accent
    bar:SetStatusBarColor(accent[1], accent[2], accent[3], 1)
    bar.track = bar:CreateTexture(nil, "BACKGROUND")
    bar.track:SetAllPoints(bar)
    local track = style.colors.track
    bar.track:SetColorTexture(track[1], track[2], track[3], track[4])
    return bar
end

local function StyleLine(line, style)
    local state = Adapter.lines[line]
    local mode = line:IsShown() and line.mode or nil
    local function State()
        state = state or {}
        Adapter.lines[line] = state
        return state
    end

    if mode == "zone" then
        State()
        if state.labelAlpha == nil then state.labelAlpha = line.label:GetAlpha() end
        line.label:SetAlpha(state.labelAlpha * style.deep.zoneAlpha)
    elseif state and state.labelAlpha ~= nil then
        line.label:SetAlpha(state.labelAlpha)
        state.labelAlpha = nil
    end

    if mode == "quest" and IsComplete(line.Quest) then
        State()
        if not state.check then
            state.check = line:CreateTexture(nil, "OVERLAY")
            state.check:SetTexture(Addon.Media.TEXTURES.check)
        end
        -- Right after the title text; the label itself spans the tracker width.
        -- A long title pushes the mark into Questie's 30px right margin.
        local _, size = line.label:GetFont()
        size = size or 12
        local width = math.min(line.label:GetUnboundedStringWidth() or 0, line.label:GetWidth() or 0)
        state.check:ClearAllPoints()
        state.check:SetPoint("LEFT", line.label, "LEFT", width + 3, 0)
        state.check:SetSize(size, size)
        SetColor(state.check, style.colors.accent, 1)
        state.check:Show()
    elseif state and state.check then
        state.check:Hide()
    end

    local value, maximum
    if mode == "objective" then value, maximum = Progress(line.Objective, line.label:GetText()) end
    -- Lines can parent secure quest item buttons: no new child frame in combat
    -- (the bar appears with the next layout after combat).
    if value and not (state and state.bar) and InCombatLockdown and InCombatLockdown() then value = nil end
    if value then
        State()
        state.bar = state.bar or NewBar(line, style)
        state.bar:SetMinMaxValues(0, maximum)
        state.bar:SetValue(value)
        state.bar:Show()
    elseif state and state.bar then
        state.bar:Hide()
    end
end

local function StyleHeader(style)
    local module = Module("TrackerHeaderFrame")
    local icon = module and module.headerFrame and module.headerFrame.questieIcon
    if not (icon and icon.texture) then return end
    local header = Adapter.header
    if not header then
        header = { icon = icon, dot = icon:CreateTexture(nil, "ARTWORK") }
        header.dot:SetTexture(Addon.Media.TEXTURES.dot)
        header.dot:SetPoint("CENTER", icon, "CENTER", 0, 0)
        Adapter.header = header
    end
    if header.alpha == nil then header.alpha = icon.texture:GetAlpha() end
    icon.texture:SetAlpha(0)
    header.dot:SetSize(style.deep.dotSize, style.deep.dotSize)
    SetColor(header.dot, style.colors.accent, 1)
    header.dot:Show()
end

function Adapter:Restyle()
    local style, pool = self.style or Addon.Style, Module("TrackerLinePool")
    StyleHeader(style)
    local index, line = 1, pool.GetLine(1)
    while line do
        if line.label then StyleLine(line, style) end
        index = index + 1
        line = pool.GetLine(index)
    end
end

-- Hooks are installed once and stay; Registry:Guard makes them do nothing
-- while the overlay is not applied.
function Adapter:Apply(style)
    if not self.hooked then
        local restyle = Registry:Guard(self, function() Adapter:Restyle() end)
        hooksecurefunc(Module("QuestieTracker"), "UpdateFormatting", restyle)
        hooksecurefunc(Module("TrackerLinePool"), "UpdateQuestLines", restyle)
        self.hooked = true
    end
    self.style, self.active, self.paused = style, true, nil
    self:Restyle()
    return "done"
end

function Adapter:Revert()
    self.active = false
    for line, state in pairs(self.lines) do
        if state.labelAlpha ~= nil then line.label:SetAlpha(state.labelAlpha); state.labelAlpha = nil end
        if state.check then state.check:Hide() end
        if state.bar then state.bar:Hide() end
    end
    local header = self.header
    if header then
        if header.alpha ~= nil then header.icon.texture:SetAlpha(header.alpha); header.alpha = nil end
        header.dot:Hide()
    end
    return "done"
end

Registry:Register(Adapter)
