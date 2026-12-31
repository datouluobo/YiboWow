-- character-order:1 (Core 1.21.0 / 0.11.0 / 0.10.0): one resolver for every
-- character order.  Covers the page-state × system-change × page-type
-- matrix, follow sync, override isolation, system-only pin, internal header
-- behaviour, custom without direction, schema 12 migration (+ idempotency),
-- preview == main order, Mail recipients == system order, Vault tooltip
-- scope, and exactly-once CHARACTER_ORDER_CHANGED notifications.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/CharacterOrderSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local CURRENT = "Player-Order-Current"
-- name / level / lastSeenAt are all distinct so each mode gives a unique order.
local ROSTER = {
    -- lastSeenAt is older than the fixture's server time, so the logged-in
    -- character is the most recent one.
    { "Player-Order-A", "Amber", 30, 1792330004 },
    { "Player-Order-B", "Birch", 90, 1792330001 },
    { "Player-Order-C", "Cedar", 60, 1792330003 },
    { "Player-Order-D", "Dune", 10, 1792330002 },
}
local BUSINESS, OTHER = "order-business", "order-other"

local function Saved(schema, system, pageSorts)
    local byID, seenOrder = {}, {}
    for index, row in ipairs(ROSTER) do
        byID[row[1]] = { id = row[1], name = row[2], realm = "ProbeRealm", class = "MAGE", level = row[3],
            lastSeenAt = row[4], seenOrder = index }
        seenOrder[row[1]] = index
    end
    return { schemaVersion = schema, characters = { byID = byID, seenOrder = seenOrder, aliases = {} },
        settings = { accountView = { characterSort = system, pageCharacterSorts = pageSorts or {},
            customCharacterOrder = { "Player-Order-D", "Player-Order-B", "Player-Order-A", "Player-Order-C" },
            hiddenCharacters = {} } } }
end

local function Configure(env) env.TEST_GUID = CURRENT end

local function Page(id)
    return { id = id, title = id == BUSINESS and "Business" or "Other", previewEnabled = true,
        GetEligibleCharacters = function(characters) return characters end,
        fields = { { id = "value", title = "Value", defaultVisible = true, defaultPreviewVisible = true } },
        Create = function() end, Refresh = function(parent, context) parent.order = context.characters end }
end

local PROJECTS = { Retail = 1, Mists = 19, Forever = 18 }
local function Start(target, saved)
    -- Retail only accepts stores stamped with its own client scope.
    if saved and not saved.clientScope then saved.clientScope = { target = target, projectID = PROJECTS[target] } end
    local env, core, event, flush = Boot(target, saved, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    Check(core:HasCapability("character-order", 1), target .. ": character-order:1 registered")
    core:RegisterAddon("OrderFixture", { requiredAPI = 15 })
    Check(core.AccountView:RegisterPage("OrderFixture", Page(BUSINESS)) ~= nil, target .. ": business page")
    Check(core.AccountView:RegisterPage("OrderFixture", Page(OTHER)) ~= nil, target .. ": second business page")
    local events = {}
    core.Events:Register("CHARACTER_ORDER_CHANGED", events, function(owner, scope) owner[#owner + 1] = scope end)
    return env, core, event, flush, events
end

local function View(core) return core.Database:GetDB().settings.accountView end
local function Names(characters)
    local names = {}
    for _, character in ipairs(characters) do names[#names + 1] = character.name end
    return table.concat(names, ",")
end
local function PageOrder(core, pageID)
    return Names((core.CharacterOrder:Apply(core.AccountView:GetVisibleCharacters(), pageID)))
end
local function Count(list) local n = 0; for _ in pairs(list) do n = n + 1 end; return n end

-- Expected order strings for the four roster characters plus the current one
-- ("ProbeCharacter", level 5, seen now).
local CURRENT_NAME = "ProbeCharacter"

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    ---------------------------------------------------------------------------
    -- 1. Runtime matrix: page state × system change × page type.
    --    Saved directly at schema 12 so the resolver (not the migration) has
    --    to deal with every record shape.
    ---------------------------------------------------------------------------
    local STATES = {
        { name = "nil", record = nil, follows = true },
        { name = "valid", record = { mode = "level", direction = "asc" }, mode = "level", direction = "asc" },
        { name = "partial", record = { mode = "level" }, mode = "level", direction = "desc" },
        { name = "partial-name", record = { mode = "name" }, mode = "name", direction = "asc" },
        { name = "custom-with-direction", record = { mode = "custom", direction = "asc", pinCurrent = true }, mode = "custom" },
        { name = "inherit", record = { mode = "inherit", direction = "asc" }, follows = true },
        { name = "invalid-mode", record = { mode = "bogus", direction = "asc" }, follows = true },
        { name = "invalid-string", record = "level", follows = true },
        { name = "pin-only", record = { pinCurrent = true }, follows = true },
    }
    local CHANGES = {
        { name = "mode", value = { mode = "name", direction = "asc", pinCurrent = false } },
        { name = "direction", value = { mode = "recent", direction = "asc", pinCurrent = false } },
        { name = "pin", value = { mode = "recent", direction = "desc", pinCurrent = true } },
    }
    for _, state in ipairs(STATES) do
        for _, change in ipairs(CHANGES) do
            for _, pageType in ipairs({ "internal", "business" }) do
                local pageID = pageType == "internal" and "characters" or BUSINESS
                local label = target .. " " .. state.name .. "×" .. change.name .. "×" .. pageType
                local records = {}
                if state.record ~= nil then records[pageID] = state.record end
                local _, core, _, flush, events = Start(target, Saved(12,
                    { mode = "recent", direction = "desc", pinCurrent = false }, records))
                local before = core.CharacterOrder:Resolve(pageID)
                local follows = state.follows or pageType == "internal"
                -- Invalid / internal records are cleaned on read; valid ones are normalized.
                local stored = View(core).pageCharacterSorts[pageID]
                if follows then
                    Check(stored == nil, label .. ": follow is stored as nil, got " .. tostring(stored))
                    Check(before.source == "system" and before.mode == "recent" and before.direction == "desc", label .. ": follow resolves system")
                else
                    Check(type(stored) == "table" and stored.pinCurrent == nil, label .. ": override never stores pinCurrent")
                    Check(stored.mode == state.mode and stored.direction == (state.mode ~= "custom" and state.direction or nil),
                        label .. ": override normalized without system fallback")
                    Check(before.source == "page" and before.mode == state.mode, label .. ": override resolves page")
                end
                local count = #events
                core.CharacterOrder:SetSystem(change.value)
                Check(#events == count + 1 and events[#events] == "*", label .. ": one system event")
                flush()
                local after = core.CharacterOrder:Resolve(pageID)
                Check(after.pinCurrent == change.value.pinCurrent, label .. ": pin always system")
                if follows then
                    Check(after.source == "system" and after.mode == change.value.mode and after.direction == change.value.direction,
                        label .. ": follow page syncs with system")
                else
                    Check(after.source == "page" and after.mode == before.mode and after.direction == before.direction,
                        label .. ": override isolated from system change")
                end
                Check(after.system.mode == change.value.mode, label .. ": resolution reports system")
                -- The page order really uses the resolution, with pin from the system only.
                local order = core.CharacterOrder:Apply(core.AccountView:GetVisibleCharacters(), pageID)
                local expected = core.CharacterSort:Sort(core.AccountView:GetVisibleCharacters(),
                    { mode = after.mode, direction = after.direction, pinCurrent = change.value.pinCurrent },
                    CURRENT, core.AccountView:GetCustomCharacterOrder())
                Check(Names(order) == Names(expected), label .. ": order uses resolution, got " .. Names(order))
                if change.value.pinCurrent then Check(order[1].id == CURRENT, label .. ": system pin puts current first") end
            end
        end
    end

    ---------------------------------------------------------------------------
    -- 2. Concrete orders, custom ignores direction, override writes.
    ---------------------------------------------------------------------------
    local _, core, _, flush, events = Start(target, Saved(12, { mode = "recent", direction = "desc", pinCurrent = false }))
    Check(PageOrder(core, BUSINESS) == CURRENT_NAME .. ",Amber,Cedar,Dune,Birch", target .. ": recent desc")
    core.CharacterOrder:SetPage(BUSINESS, { mode = "level", direction = "desc", pinCurrent = true })
    local stored = View(core).pageCharacterSorts[BUSINESS]
    Check(stored.mode == "level" and stored.direction == "desc" and stored.pinCurrent == nil, target .. ": SetPage drops pinCurrent")
    Check(PageOrder(core, BUSINESS) == "Birch,Cedar,Amber,Dune," .. CURRENT_NAME, target .. ": page level desc, no page pin")
    Check(PageOrder(core, OTHER) == CURRENT_NAME .. ",Amber,Cedar,Dune,Birch", target .. ": other page unaffected")
    core.CharacterOrder:SetSystem({ mode = "recent", direction = "desc", pinCurrent = true })
    Check(PageOrder(core, BUSINESS) == CURRENT_NAME .. ",Birch,Cedar,Amber,Dune", target .. ": system pin applies to override page")
    core.CharacterOrder:SetPage(BUSINESS, { mode = "custom", direction = "asc" })
    stored = View(core).pageCharacterSorts[BUSINESS]
    Check(stored.mode == "custom" and stored.direction == nil, target .. ": custom stores no direction")
    local custom = PageOrder(core, BUSINESS)
    core.CharacterOrder:SetPage(BUSINESS, { mode = "custom", direction = "desc" })
    Check(PageOrder(core, BUSINESS) == custom and custom == CURRENT_NAME .. ",Dune,Birch,Amber,Cedar", target .. ": custom ignores direction")
    -- R3: choosing the system value does not create a frozen copy.
    core.CharacterOrder:SetPage(BUSINESS, { mode = "recent", direction = "desc" })
    Check(View(core).pageCharacterSorts[BUSINESS] == nil, target .. ": equal-to-system choice stores follow")
    core.CharacterOrder:SetSystem({ mode = "name", direction = "asc", pinCurrent = true })
    Check(core.CharacterOrder:Resolve(BUSINESS).mode == "name", target .. ": equal-to-system page keeps following")
    -- Custom vs custom system: same order even with stale direction.
    core.CharacterOrder:SetSystem({ mode = "custom", direction = "desc", pinCurrent = false })
    core.CharacterOrder:SetPage(BUSINESS, { mode = "custom" })
    Check(View(core).pageCharacterSorts[BUSINESS] == nil, target .. ": custom == custom system stores follow")
    -- Internal pages never accept overrides.
    local result = core.CharacterOrder:SetPage("characters", { mode = "level", direction = "asc" })
    Check(result == nil and View(core).pageCharacterSorts.characters == nil, target .. ": internal page cannot override")
    Check(core.AccountView:SetPageCharacterSort("overview", { mode = "level" }) == nil, target .. ": compat SetPage rejects internal")

    ---------------------------------------------------------------------------
    -- 3. Compatibility APIs keep their shapes.
    ---------------------------------------------------------------------------
    core.CharacterOrder:SetSystem({ mode = "recent", direction = "desc", pinCurrent = true })
    local view = core.AccountView
    Check(view:GetPageCharacterSort(BUSINESS).mode == "inherit", target .. ": compat follow = inherit")
    local effective = view:GetEffectiveCharacterSort(BUSINESS)
    Check(effective.inherited == true and effective.source == "system" and effective.pinCurrent == true, target .. ": compat effective follow")
    view:SetPageCharacterSort(BUSINESS, { mode = "level", direction = "asc", pinCurrent = false })
    effective = view:GetEffectiveCharacterSort(BUSINESS)
    Check(effective.inherited == false and effective.mode == "level" and effective.pinCurrent == true, target .. ": compat override ignores page pin")
    Check(view:GetPageCharacterSort(BUSINESS).pinCurrent == true, target .. ": compat page sort reports system pin")
    view:SetPageCharacterSort(BUSINESS, { mode = "inherit" })
    Check(View(core).pageCharacterSorts[BUSINESS] == nil, target .. ": compat inherit = follow")
    view:SetPageCharacterSort(BUSINESS, { mode = "name", direction = "desc" })
    Check(view:ResetPageCharacterSort(BUSINESS) and View(core).pageCharacterSorts[BUSINESS] == nil, target .. ": compat reset writes nil")
    Check(view.CycleCharacterSort == nil, target .. ": dead CycleCharacterSort removed")
    Check(view:GetDefaultCharacterSort().mode == "recent", target .. ": compat default")

    ---------------------------------------------------------------------------
    -- 4. Events: exactly once per effective write, never for no-ops.
    ---------------------------------------------------------------------------
    local function Delta(fn) local count = #events; fn(); return #events - count, events[#events] end
    Check(Delta(function() core.CharacterOrder:SetSystem({ mode = "recent", direction = "desc", pinCurrent = true }) end) == 0, target .. ": same system no event")
    local n, scope = Delta(function() core.CharacterOrder:SetPage(BUSINESS, { mode = "level", direction = "desc" }) end)
    Check(n == 1 and scope == BUSINESS, target .. ": SetPage one event with pageID")
    Check(Delta(function() core.CharacterOrder:SetPage(BUSINESS, { mode = "level", direction = "desc" }) end) == 0, target .. ": same page no event")
    n, scope = Delta(function() core.CharacterOrder:FollowSystem(BUSINESS) end)
    Check(n == 1 and scope == BUSINESS, target .. ": FollowSystem one event")
    Check(Delta(function() core.CharacterOrder:FollowSystem(BUSINESS) end) == 0, target .. ": follow again no event")
    core.CharacterOrder:SetPage(BUSINESS, { mode = "level", direction = "desc" })
    core.CharacterOrder:SetPage(OTHER, { mode = "name", direction = "desc" })
    View(core).pageCharacterSorts["unloaded-addon-page"] = { mode = "level", direction = "asc" }
    local list = core.CharacterOrder:ListOverrides()
    Check(#list == 3 and list[1].pageID == BUSINESS and list[2].pageID == OTHER and list[3].registered == false,
        target .. ": ListOverrides includes unloaded pages, registered first")
    n, scope = Delta(function() Check(core.CharacterOrder:ResetAllPages() == 3, target .. ": reset count") end)
    Check(n == 1 and scope == "*" and Count(View(core).pageCharacterSorts) == 0, target .. ": ResetAllPages one event, all follow")
    Check(Delta(function() core.CharacterOrder:ResetAllPages() end) == 0, target .. ": reset again no event")
    n = Delta(function() core.AccountView:MoveCustomCharacter("Player-Order-B", 1) end)
    Check(n == 1, target .. ": custom order move notifies")
    flush()

    ---------------------------------------------------------------------------
    -- 5. Preview and main window use the same order.
    ---------------------------------------------------------------------------
    core.CharacterOrder:SetPage(BUSINESS, { mode = "level", direction = "asc" })
    local page = core.AccountView._pages[BUSINESS]
    local main = core.AccountView:BuildContext(page)
    local preview = core.AccountView:BuildContext(page, { preview = true })
    Check(Names(main.characters) == Names(preview.characters) and Names(main.characters) == PageOrder(core, BUSINESS),
        target .. ": preview order == main order == resolver")
    Check(main.characterSort.source == "page" and main.characterSort.inherited == false, target .. ": context.characterSort source")
    core.CharacterOrder:FollowSystem(BUSINESS)

    ---------------------------------------------------------------------------
    -- 6. Header: labels, internal pages never change the system silently.
    ---------------------------------------------------------------------------
    core.CharacterOrder:SetSystem({ mode = "recent", direction = "desc", pinCurrent = false })
    core.AccountView:ShowPage("characters"); flush()
    local button = core.AccountView.frame.sortButton
    Check(button.shown ~= false and #button.options == 2, target .. ": internal header has follow + open settings only")
    Check(button.options[1].value == "inherit" and button.options[2].value == "open-settings", target .. ": internal options")
    Check(button.value == "inherit", target .. ": internal header shows follow")
    local function CheckHeader(full)
        local label = target == "Forever" and (core.Locale:GetLanguage() == "zh" and core:Text("CORE.CHARACTER_SORTING") or "Character sort") or full
        Check(button.label:GetText() == label and button.sortCaption == full, target .. ": header and tooltip: " .. full)
        if target == "Forever" then
            local theme = core.UITheme
            local width = theme:MeasureText(theme.Font.body, label) + math.ceil(button.arrow:GetStringWidth()) + 24
            Check(button:GetWidth() == width, target .. ": width follows only the fixed label and arrow")
        end
    end
    if target == "Forever" then
        button:SetValue("inherit"); button.onValueChanged("inherit", button.options[1]); flush()
    end
    CheckHeader(core:Text("CORE.ORDER_HEADER_FOLLOW", core:Text("CORE.RECENT_LOGIN") .. " ↓"))
    local beforeSystem = core.CharacterOrder:GetSystem()
    local count = #events
    button:SetValue("open-settings"); button.onValueChanged("open-settings", button.options[2]); flush()
    local afterSystem = core.CharacterOrder:GetSystem()
    Check(#events == count and afterSystem.mode == beforeSystem.mode and afterSystem.direction == beforeSystem.direction,
        target .. ": internal header does not modify system")
    Check(core.AccountView.activePageID == "settings" and core.AccountView.settingsTargetPageID == "ordering", target .. ": opens ordering settings")

    core.AccountView:ShowPage(BUSINESS); flush()
    button = core.AccountView.frame.sortButton
    Check(button.options[1].value == "inherit" and button.options[1].label == core:Text("CORE.ORDER_FOLLOW_OPTION", core:Text("CORE.RECENT_LOGIN") .. " ↓"),
        target .. ": first option names current system value")
    local function Choose(value)
        for _, option in ipairs(button.options) do
            if option.value == value then button:SetValue(value); button.onValueChanged(value, option); flush(); return true end
        end
        return false
    end
    Check(Choose("level:desc"), target .. ": choose level desc")
    Check(View(core).pageCharacterSorts[BUSINESS].mode == "level" and core.CharacterOrder:GetSystem().mode == "recent", target .. ": header writes page only")
    button = core.AccountView.frame.sortButton
    CheckHeader(core:Text("CORE.ORDER_HEADER_PAGE", core:Text("CORE.CHARACTER_LEVEL") .. " ↓"))
    Check(button.value == "level:desc", target .. ": dropdown shows the override")
    Check(Choose("custom") and View(core).pageCharacterSorts[BUSINESS].direction == nil, target .. ": header custom has no direction")
    CheckHeader(core:Text("CORE.ORDER_HEADER_PAGE", core:Text("CORE.CUSTOM")))
    Check(Choose("recent:desc") and View(core).pageCharacterSorts[BUSINESS] == nil, target .. ": header choosing system value = follow")
    Check(Choose("name:asc") and Choose("inherit") and View(core).pageCharacterSorts[BUSINESS] == nil, target .. ": header follow")
    -- Narrow window: a shorter caption that fits the width budget.
    core.AccountView.frame:SetWidth(380)
    core.AccountView:UpdateHeaderControls(BUSINESS)
    button = core.AccountView.frame.sortButton
    local narrow = button.label:GetText()
    Check(narrow ~= core:Text("CORE.ORDER_HEADER_FOLLOW", core:Text("CORE.RECENT_LOGIN") .. " ↓") and button:GetWidth() <= 140,
        target .. ": narrow window uses a short caption, got " .. tostring(narrow) .. " @" .. tostring(button:GetWidth()))
    Check(button.sortCaption == core:Text("CORE.ORDER_HEADER_FOLLOW", core:Text("CORE.RECENT_LOGIN") .. " ↓"), target .. ": tooltip keeps full caption")
    core.AccountView.frame:SetWidth(1120)

    ---------------------------------------------------------------------------
    -- 7. Settings › 角色与排序: page override list.
    ---------------------------------------------------------------------------
    core.CharacterOrder:SetPage(BUSINESS, { mode = "level", direction = "asc" })
    core.CharacterOrder:SetPage(OTHER, { mode = "name", direction = "desc" })
    core.AccountView:ShowSettings("sorting"); flush()
    Check(not core.AccountView._pages.settings.lastError, target .. ": sorting renders: " .. tostring(core.AccountView._pages.settings.lastError))
    -- settings-workbench:2: one table row per page with an order dropdown.
    local rows, resetAll = {}, nil
    local function Scan()
        rows, resetAll = {}, nil
        for _, row in ipairs(core.AccountView.frame.instances.settings.rows) do
            if row.shown ~= false and row.controlType == "order-row" then rows[row.pageID] = row end
            if row.shown ~= false and row.controlType == "button" and row.settingKey == "ordering.followAll" then resetAll = row end
        end
    end
    Scan()
    Check(rows[BUSINESS] and rows[OTHER] and resetAll, target .. ": page table rows and follow-all present")
    Check(rows[BUSINESS].sort.value == "level:asc" and rows[OTHER].sort.value == "name:desc", target .. ": rows show overrides")
    local sort = rows[BUSINESS].sort
    sort:SetValue("inherit"); sort.onValueChanged("inherit", sort.options[1]); flush()
    Check(View(core).pageCharacterSorts[BUSINESS] == nil and View(core).pageCharacterSorts[OTHER] ~= nil, target .. ": row restores one page")
    Scan()
    resetAll.scripts.OnClick(resetAll, "LeftButton"); flush()
    Check(Count(View(core).pageCharacterSorts) == 0, target .. ": reset-all restores every page")

    ---------------------------------------------------------------------------
    -- 8. Mail recipients follow the SYSTEM order, never the Mail page override.
    ---------------------------------------------------------------------------
    local mailEnv = setmetatable({}, { __index = _G })
    mailEnv._G = mailEnv
    mailEnv.YiboMail = { T = function(_, key) return key end, Target = {} }
    mailEnv.YiboMail.Core = core
    mailEnv.YiboMail.db = {}
    local chunk = assert(loadfile("YiboMail/Recipients.lua")); setfenv(chunk, mailEnv); chunk()
    local R = mailEnv.YiboMail.Recipients
    R:Initialize()
    core.AccountView:RegisterPage("OrderFixture", Page("mail-inbox"))
    core.CharacterOrder:SetSystem({ mode = "name", direction = "desc", pinCurrent = false })
    core.CharacterOrder:SetPage("mail-inbox", { mode = "level", direction = "asc" })
    local function Recipients()
        local names = {}
        for _, entry in ipairs(R:Candidates("characters")) do names[#names + 1] = entry.address:match("^([^-]+)") end
        return table.concat(names, ",")
    end
    Check(Recipients() == "Dune,Cedar,Birch,Amber", target .. ": recipients use system name desc, got " .. Recipients())
    core.CharacterOrder:SetSystem({ mode = "level", direction = "desc", pinCurrent = false })
    Check(Recipients() == "Birch,Cedar,Amber,Dune", target .. ": recipients follow system change, got " .. Recipients())
    local revision = R.revision
    core.CharacterOrder:SetPage("mail-inbox", { mode = "name", direction = "asc" })
    Check(R.revision == revision, target .. ": page override does not invalidate recipients")
    core.CharacterOrder:SetSystem({ mode = "name", direction = "asc", pinCurrent = false })
    Check(R.revision == revision + 1, target .. ": system change invalidates recipients once")

    ---------------------------------------------------------------------------
    -- 9. Vault tooltip scope follows the vault page's resolution; its query
    --    cache keys on the ordered IDs, so an order change is a new key.
    ---------------------------------------------------------------------------
    local vaultEnv = setmetatable({ YiboVault = { AccountPage = {}, db = { settings = { tooltipRealmScope = "all" } } }, YiboCore = core }, { __index = _G })
    vaultEnv._G = vaultEnv
    chunk = assert(loadfile("YiboVault/Common/TooltipScope.lua")); setfenv(chunk, vaultEnv); chunk()
    local function VaultScope() return table.concat(vaultEnv.YiboVault.AccountPage:GetTooltipScope().characterIDs, ",") end
    local first = VaultScope()
    core.CharacterOrder:SetSystem({ mode = "level", direction = "asc", pinCurrent = false })
    Check(VaultScope() ~= first, target .. ": vault scope key changes with system order")
    core.CharacterOrder:SetPage("vault-items", { mode = "name", direction = "asc" })
    local second = VaultScope()
    core.CharacterOrder:SetSystem({ mode = "level", direction = "desc", pinCurrent = false })
    Check(VaultScope() == second, target .. ": vault override isolated from system")

    ---------------------------------------------------------------------------
    -- 10. Migration (schema 12) samples, through a real boot and directly.
    ---------------------------------------------------------------------------
    local system = { mode = "level", direction = "desc", pinCurrent = true }
    local old = {
        a = { mode = "inherit", direction = "asc", pinCurrent = true }, -- inherit → follow
        b = { mode = "level", direction = "desc", pinCurrent = false },  -- equal to system → follow
        c = { mode = "level", direction = "asc", pinCurrent = true },   -- valid → keep, drop pin
        d = { mode = "name" },                                          -- partial → default dir asc
        e = { mode = "recent", direction = "sideways" },                -- bad dir → default desc
        f = "level",                                                    -- non-table → follow
        g = { mode = "bogus" },                                         -- invalid → follow
        h = { mode = "custom", direction = "asc", pinCurrent = true },  -- custom → { mode = custom }
        i = { mode = "seen" },                                          -- legacy seen → custom
        characters = { mode = "name", direction = "asc" },              -- Core page → follow
        overview = { mode = "recent", direction = "asc" },
    }
    local _, migrated = Start(target, Saved(11, system, old))
    local records = View(migrated).pageCharacterSorts
    Check(migrated.Database:GetDB().schemaVersion == migrated.Migrations.CURRENT_SCHEMA
        and migrated.Database:GetDB().migrationHistory[12] ~= nil, target .. ": schema 12 step ran, store at current schema")
    Check(records.a == nil and records.b == nil and records.f == nil and records.g == nil, target .. ": inherit/equal/invalid become follow")
    Check(records.characters == nil and records.overview == nil, target .. ": Core page records removed")
    Check(records.c.mode == "level" and records.c.direction == "asc" and records.c.pinCurrent == nil, target .. ": valid kept, pin dropped")
    Check(records.d.mode == "name" and records.d.direction == "asc", target .. ": partial gets mode default (not system desc)")
    Check(records.e.mode == "recent" and records.e.direction == "desc", target .. ": invalid direction gets mode default")
    Check(records.h.mode == "custom" and records.h.direction == nil and records.h.pinCurrent == nil, target .. ": custom has no direction")
    Check(records.i.mode == "custom", target .. ": seen → custom")
    Check(Count(records) == 5, target .. ": only real overrides remain")
    Check(migrated.CharacterOrder:GetSystem().pinCurrent == true and migrated.CharacterOrder:GetSystem().mode == "level", target .. ": system untouched")
    -- Idempotent: a second pass changes nothing.
    local snapshot = migrated.Defaults:Copy(records)
    Check(migrated.Migrations.CleanPageCharacterSorts(View(migrated)) == 0, target .. ": second pass reports no change")
    for key, value in pairs(snapshot) do
        Check(records[key].mode == value.mode and records[key].direction == value.direction, target .. ": idempotent " .. key)
    end
    -- A restart from the migrated store keeps the result unchanged.
    local again = migrated.Defaults:Copy(migrated.Database:GetDB())
    local _, restarted = Start(target, again)
    Check(Count(View(restarted).pageCharacterSorts) == 5 and View(restarted).pageCharacterSorts.c.direction == "asc", target .. ": restart keeps migrated overrides")
    -- Store validation no longer rejects odd page records (they are cleaned instead).
    local odd = Saved(11, { mode = "recent", direction = "desc", pinCurrent = false }, { z = "bad" })
    local _, tolerant = Start(target, odd)
    Check(View(tolerant).pageCharacterSorts.z == nil, target .. ": non-table record migrated to follow")
    -- Direct sample: non-table pageCharacterSorts.
    local bare = { characterSort = { mode = "recent", direction = "desc" }, pageCharacterSorts = "oops" }
    Check(migrated.Migrations.CleanPageCharacterSorts(bare) == 1 and type(bare.pageCharacterSorts) == "table", target .. ": non-table container rebuilt")
end

print("PASS character order: " .. checks .. " checks")
