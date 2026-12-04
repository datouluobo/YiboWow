-- A1: Settings › 角色与排序 › sort controls (默认排序 dropdown, 排序方向 button,
-- 当前角色置顶 checkbox). They called Copy / DefaultDirection, which were only
-- locals in AccountView.lua, so every click errored and "自定义" showed in the
-- dropdown but was never saved and reverted on page switch.
-- This spec clicks the real controls through their scripts, switches pages,
-- rebuilds the window and restarts from saved variables, on every target.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/SortSettingsSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local function Configure(env) env.TEST_GUID = "Player-Sort-1" end

local function Rows(core)
    local instance = core.AccountView.frame.instances.settings
    local found = {}
    -- Sort controls are always the first rows of 角色与排序.
    for _, row in ipairs(instance.rows) do
        if row.shown ~= false then
            local text = row.label and row.label.GetText and row.label:GetText() or ""
            if row.controlType == "dropdown" and text == core:Text("CORE.DEFAULT_CHARACTER_SORTING") then found.mode = row.dropdown end
            if row.controlType == "button" and (text:find(core:Text("CORE.ASCENDING"), 1, true) or text:find(core:Text("CORE.DESCENDING"), 1, true)) then found.direction = row end
            if row.controlType == "check" and text == core:Text("CORE.PIN_CURRENT_CHARACTER") then found.pin = row end
        end
    end
    return found
end

local function OpenSorting(core, flush)
    core.AccountView:ShowSettings("sorting"); flush()
    Check(not core.AccountView._pages.settings.lastError, "sorting renders: " .. tostring(core.AccountView._pages.settings.lastError))
    return Rows(core)
end

-- Click a dropdown option exactly like the menu button does.
local function Choose(dropdown, value)
    for _, option in ipairs(dropdown.options) do
        if option.value == value then
            dropdown:SetValue(option.value)
            dropdown.onValueChanged(option.value, option)
            return true
        end
    end
    return false
end

local function Saved(core) return core.Database:GetDB().settings.accountView.characterSort end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event, flush = Boot(target, nil, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    Check(Saved(core).mode == "recent" and Saved(core).direction == "desc", target .. ": default sort")

    -- 1. 默认排序 → 自定义 (the user-reported case).
    local rows = OpenSorting(core, flush)
    Check(rows.mode and rows.direction and rows.pin, target .. ": three sort controls present")
    local ok, err = pcall(Choose, rows.mode, "custom")
    Check(ok and err, target .. ": choosing 自定义 does not error: " .. tostring(err))
    flush()
    Check(Saved(core).mode == "custom", target .. ": 自定义 saved, got " .. tostring(Saved(core).mode))
    Check(not core.AccountView._pages.settings.lastError, target .. ": page still renders after the change")
    rows = Rows(core)
    Check(rows.mode.value == "custom", target .. ": dropdown shows the saved value")
    Check(rows.direction == nil, target .. ": direction hidden for custom order")

    -- 2. Page switch and back: still 自定义.
    core.AccountView:ShowPage("characters"); flush()
    core.AccountView:ShowSettings("core"); flush()
    rows = OpenSorting(core, flush)
    Check(rows.mode.value == "custom" and Saved(core).mode == "custom", target .. ": 自定义 persists after page switch")

    -- 3. 默认排序 → 名称 sets its default direction (asc).
    Check(pcall(Choose, rows.mode, "name"), target .. ": choose name")
    flush(); rows = Rows(core)
    Check(Saved(core).mode == "name" and Saved(core).direction == "asc", target .. ": name uses its default direction")

    -- 4. 排序方向 button toggles and saves.
    Check(rows.direction and rows.direction.scripts.OnClick, target .. ": direction button wired")
    local okDirection, directionError = pcall(rows.direction.scripts.OnClick, rows.direction, "LeftButton")
    Check(okDirection, target .. ": direction click does not error: " .. tostring(directionError))
    flush()
    Check(Saved(core).direction == "desc", target .. ": direction toggled to desc")

    -- 5. 当前角色置顶 checkbox saves.
    rows = Rows(core)
    Check(rows.pin.scripts.OnClick, target .. ": pin checkbox wired")
    local okPin, pinError = pcall(rows.pin.scripts.OnClick, rows.pin, "LeftButton")
    Check(okPin, target .. ": pin click does not error: " .. tostring(pinError))
    flush()
    Check(Saved(core).pinCurrent == true, target .. ": pin saved")
    rows = Rows(core)
    Check(rows.pin:GetChecked() == true, target .. ": checkbox shows saved pin")

    -- 6. Window rebuild (hide + reopen) keeps everything.
    core.AccountView.frame:Hide(); flush()
    rows = OpenSorting(core, flush)
    Check(rows.mode.value == "name" and rows.pin:GetChecked() == true, target .. ": state after window rebuild")

    -- 6b. character-order:1 semantics: these controls write the SYSTEM order
    -- only (never a page record), pin is system-only, and the section lists
    -- page overrides (none yet).
    local pageSorts = core.Database:GetDB().settings.accountView.pageCharacterSorts
    Check(next(pageSorts) == nil, target .. ": settings controls never write page records")
    local system = core.CharacterOrder:Resolve(nil)
    Check(system.source == "system" and system.mode == "name" and system.pinCurrent == true, target .. ": resolver sees system")
    -- settings-workbench:2: with no overrides 全部恢复跟随系统 is disabled.
    local followAll
    for _, row in ipairs(core.AccountView.frame.instances.settings.rows) do
        if row.controlType == "button" and row.shown ~= false and row.settingKey == "ordering.followAll" then followAll = row end
    end
    Check(followAll and followAll.state == "disabled", target .. ": follow-all disabled while every page follows")
    Check(core.AccountView.settingsTargetPageID == "ordering", target .. ": legacy sorting target maps to ordering")

    -- 7. Restart from SavedVariables keeps everything; custom round-trips too.
    Check(pcall(Choose, rows.mode, "custom")); flush()
    local saved = core.Defaults:Copy(core.Database:GetDB())
    local _, restored, revent, rflush = Boot(target, saved, nil, Configure)
    revent("ADDON_LOADED"); revent("PLAYER_LOGIN"); revent("PLAYER_ENTERING_WORLD"); rflush()
    local sort = restored.AccountView:GetDefaultCharacterSort()
    Check(sort.mode == "custom" and sort.pinCurrent == true, target .. ": custom + pin survive restart")
    rows = OpenSorting(restored, rflush)
    Check(rows.mode.value == "custom" and rows.pin:GetChecked() == true, target .. ": restored controls show saved values")
end

print("PASS sort settings controls: " .. checks .. " checks")
