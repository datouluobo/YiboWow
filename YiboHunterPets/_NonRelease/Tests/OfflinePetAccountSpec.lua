-- DEV-018 Mists/Retail: account pet table, duplicate appearance marks,
-- search/family filters, Tooltip "owned" matching and target differences.
-- Run from the repository root with Lua 5.1.
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function check(value, message) checks = checks + 1; assert(value, message) end

local function group(items, at, complete)
    if complete == false then return nil end
    return { capturedAt = at or 100, completeness = "complete", coverage = "synthetic", sourceBuild = "fixture", items = items }
end

for _, target in ipairs({ "Retail", "Mists" }) do
    local env, core, fire, flush = Boot(target)
    local display, guid = 500, "wolf"
    local createFrame = env.CreateFrame
    env.CreateFrame = function(kind, ...)
        local frame = createFrame(kind, ...)
        if kind == "PlayerModel" or kind == "DressUpModel" then
            function frame:SetCreature(id) if id == 123 then display = 500 elseif id == 59139 then display = 45172 end end
            function frame:SetUnit(unit) if unit == "target" then display = 500 end end
            function frame:GetDisplayInfo() return display end
            function frame:SetDisplayInfo(id) self.displayID = id end
            function frame:ClearModel() self.displayID = nil end
        end
        return frame
    end
    fire("ADDON_LOADED"); fire("PLAYER_LOGIN"); flush()
    check(core:IsInitialized())
    check(core:RegisterAddon("YiboBeastPaths", { requiredAPI = 14, version = "2.0.1" }))
    local ns = { pets = {}, routeNodeTooltips = {} }
    local function load(path)
        local chunk = assert(loadfile("YiboHunterPets/" .. path))
        setfenv(chunk, env); chunk("YiboHunterPets", ns)
    end
    load(target .. "/Target.lua")
    for _, name in ipairs({ "OfflinePetSnapshot", "OfflinePetCoreGate", "OfflinePetAccount", "OfflinePetTooltip",
        "OfflinePetPage", "OfflinePetRenderer" }) do load("Stable/" .. name .. ".lua") end
    -- Retail matches species; Mists exposes family only.
    if target == "Mists" then load("Mists/OfflinePetReader.lua") end
    if target == "Retail" then
        load("Retail/TooltipEvidence.lua")
        load("Retail/OfflinePetReader.lua")
        env.GetBuildInfo = function() return "12.1.7", "fixture" end
        env.C_StableInfo = {
            IsAtStableMaster = function() return false end,
            GetNumActivePets = function() return 1 end,
            GetActivePetList = function()
                return { { name = "Wolf", icon = 1, level = 100, familyName = "Wolf", slotID = 3, creatureID = 7002 } }
            end,
        }
        check(ns.ReadActivePets().active[1].creatureID == 7002, "active roster away from stable")
        env.C_StableInfo.GetNumActivePets = function() return 2 end
        check(ns.ReadActivePets() == nil, "partial roster rejected")
    end
    local Account, Tooltip = ns.OfflinePetAccount, ns.OfflinePetTooltip
    check(Tooltip.Supported(), "both targets provide evidence")

    local root = { offlinePets = { schema = 1, target = target, characters = {
        alpha = { active = group({ { slotID = 1, name = "Wolfie", family = "Wolf", level = 90, displayID = 500, creatureID = 7001 } }),
            stable = group({ { slotID = 9, name = "Kitty", family = "Cat", level = 85, displayID = 600, creatureID = 7002 },
                { slotID = 7, name = "Wolf Two", family = "Wolf", level = 80, displayID = 500, creatureID = 7003 } }) },
        beta = { active = group({ { slotID = 2, name = "Spot", family = "Cat", level = 90, displayID = 600, creatureID = 7002 } }),
            stable = group({}) },
        -- Observation only: completeness unverified, still projected and labelled.
        gamma = { observation = { completeness = "unverified", capturedAt = 300, sourceBuild = "fixture", coverage = "candidate",
            active = { { slotID = 1, name = "Seen", family = "Bear", level = 70, displayID = 700 } }, stable = {} } },
        mage = { active = group({ { slotID = 1, name = "Ghost", family = "Wolf", displayID = 500 } }), stable = group({}) },
    } } }
    local characters = {
        { id = "alpha", class = "HUNTER", name = "Alpha", realm = "R" },
        { id = "beta", class = "HUNTER", name = "Beta", realm = "R" },
        { id = "gamma", class = "HUNTER", name = "Gamma", realm = "R" },
        { id = "mage", class = "MAGE", name = "Mage", realm = "R" },
        { id = "empty", class = "HUNTER", name = "Empty", realm = "R" },
    }
    local function text(key, ...)
        local args = { ... }
        for i = 1, select("#", ...) do args[i] = tostring(args[i]) end
        return #args > 0 and (key .. "(" .. table.concat(args, "|") .. ")") or key
    end
    local function name(character) return character.name end

    -- Merge: only hunters with snapshots, every group, positions by slot order.
    local rows = ns.OfflinePetPage.Project(root, target, characters, name)
    check(#rows == 3, "alpha, beta, gamma only")
    local entries = Account.Build(rows)
    check(#entries == 5, "all pets merged")
    local byName = {}
    for _, entry in ipairs(entries) do byName[entry.pet.name] = entry end
    check(byName["Wolf Two"].group == "stable" and byName["Wolf Two"].position == 1)
    check(byName.Kitty.position == 2 and Account.Position(byName.Kitty, text) == "OFFLINE_POSITION_STABLE(2)")
    check(Account.Position(byName.Wolfie, text) == "OFFLINE_POSITION_ACTIVE")
    check(byName.Seen.complete == false and byName.Wolfie.complete == true)
    check(byName.Ghost == nil, "non-hunter never merged")
    -- Duplicate appearance: displayID 500 and 600 appear twice, 700 once.
    check(Account.IsDuplicate(byName.Wolfie) and byName.Wolfie.sameAppearance == 2)
    check(Account.IsDuplicate(byName.Spot) and Account.IsDuplicate(byName.Kitty))
    check(not Account.IsDuplicate(byName.Seen))
    local noID = Account.Build({ { id = "x", name = "X", active = group({ { slotID = 1, name = "A" }, { slotID = 2, name = "B" } }) } })
    check(not Account.IsDuplicate(noID[1]) and not Account.IsDuplicate(noID[2]), "unknown display IDs are never duplicates")
    -- Search and family filters, alone and combined; hunter name searchable.
    check(#Account.Filter(entries, "", "Wolf", text) == 2)
    check(#Account.Filter(entries, "kit", "", text) == 1)
    check(#Account.Filter(entries, "beta", "", text) == 1)
    check(#Account.Filter(entries, "wolf", "Cat", text) == 0)
    check(#Account.Filter(entries, "TWO", "Wolf", text) == 1)
    local families = Account.Families(entries, text)
    check(#families == 3 and families[1] == "Bear")

    -- Tooltip matching (pure policy).
    local hitDisplay = Tooltip.Match(entries, { displayID = 600 })
    check(hitDisplay.kind == "appearance" and #hitDisplay.hits == 2)
    local line = Tooltip.FormatLine(hitDisplay, text)
    check(line:find("^TOOLTIP_OWNED_APPEARANCE") and not line:find("Alpha", 1, true) and not line:find("Beta", 1, true))
    local species = Tooltip.Match(entries, { npcID = 7002 })
    check(species.kind == "species" and #species.hits == 2)
    check(Tooltip.FormatLine(species, text):find("^TOOLTIP_OWNED_SPECIES"))
    check(Tooltip.Match(entries, { npcID = 9999 }) == nil, "miss shows nothing")
    check(Tooltip.Match(entries, {}) == nil and Tooltip.Match(entries, nil) == nil, "no evidence shows nothing")
    check(Tooltip.Match(entries, { displayID = 0 / 0 }) == nil)
    local many = {}
    for i = 1, 5 do many[i] = { characterName = "H" .. i, group = "stable", position = i, pet = { creatureID = 1 } } end
    local merged = Tooltip.FormatLine(Tooltip.Match(many, { npcID = 1 }), text)
    check(merged == text("TOOLTIP_OWNED_SPECIES", text("TOOLTIP_STABLE")), "collapse repeated slots")
    many[1].group = "active"
    local both = Tooltip.FormatLine(Tooltip.Match(many, { npcID = 1 }), text)
    check(both:find("TOOLTIP_ACTIVE") and both:find("TOOLTIP_STABLE"), "both locations")

    -- Whole decision for a hovered unit with a controllable environment.
    local state = { ready = true, hunter = true, tameable = true }
    local tipEnv = { root = root, target = target, text = text, formatName = name,
        ready = function() return state.ready end, isHunter = function() return state.hunter end,
        isTameableTarget = function() return state.tameable end, characters = function() return characters end }
    env.UnitGUID = function() return state.guid end
    state.guid = "Creature-0-1-2-3-7002-0000ABCD"
    local unitLine = Tooltip.LineForUnit(tipEnv, "mouseover")
    if target == "Retail" then
        check(unitLine and unitLine:find("^TOOLTIP_OWNED_SPECIES"), "Retail npcID == creatureID → same species")
        check(not unitLine:find("APPEARANCE"), "Retail never claims same appearance")
        state.guid = "Creature-0-1-2-3-4242-0000ABCD"
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "miss → nothing, never 'not owned'")
        state.guid = "Player-1-0000ABCD"
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "non-creature GUID → no evidence")
        state.guid = nil
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "missing GUID → no evidence")
        env.issecretvalue = function() return true end
        state.guid = "Creature-0-1-2-3-7002-0000ABCD"
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "secret GUID → no evidence")
        env.issecretvalue = nil
        check(Tooltip.LineForUnit(tipEnv, "mouseover"))
        state.hunter = false
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "non-hunter")
        state.hunter, state.tameable = true, false
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "not tameable / player")
        state.tameable, state.ready = true, false
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "Core not ready")
        state.ready = true
        check(Tooltip.IsEnabled(root), "switch defaults on")
        check(Tooltip.SetEnabled(root, false) and Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "switch off")
        check(root.settings.tooltipOwned == false)
        Tooltip.SetEnabled(root, true)
        -- Missing or incomplete snapshots never produce a line.
        local saved = root.offlinePets
        root.offlinePets = nil
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "no snapshot → nothing")
        root.offlinePets = "future store"
        check(Tooltip.LineForUnit(tipEnv, "mouseover") == nil, "unknown store → nothing")
        root.offlinePets = saved
        -- Live environment: player/family checks.
        local live = Tooltip.LiveEnv(core, root, target, text)
        env.UnitIsPlayer = function() return false end
        env.UnitCreatureFamily = function() return "Cat" end
        check(live.isTameableTarget("mouseover"))
        env.UnitCreatureFamily = function() return nil end
        check(not live.isTameableTarget("mouseover"))
        env.UnitIsPlayer = function() return true end
        env.UnitCreatureFamily = function() return "Cat" end
        check(not live.isTameableTarget("mouseover"))
    else
        check(unitLine == nil, "no family available")
    end

    -- Each target installs one matching hook.
    local posts, callback = 0, nil
    env.Enum = { TooltipDataType = { Unit = 2 } }
    env.TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) posts = posts + 1; callback = fn end }
    local pending, scripts, delayed = nil, {}, nil
    env.C_Timer = { After = function(_, fn) pending = fn end }
    env.GameTooltip = { HookScript = function(_, key, fn) scripts[key] = fn end,
        IsShown = function() return true end, Show = function() end,
        GetUnit = function() return "wolf", "mouseover" end,
        AddLine = function(_, value) delayed = value end }
    Tooltip.Install(core, root, target, text); Tooltip.Install(core, root, target, text)
    check(posts == (target == "Retail" and 1 or 0), "single install on Retail, none on Mists")

    if target == "Mists" then
        env.UnitClass = function() return "Hunter", "HUNTER" end
        env.UnitIsPlayer = function() return false end
        env.UnitGUID = function() return guid end
        env.UnitCreatureFamily = function() return "Wolf" end
        ns.IsUnifiedPageReady = function() return true end
        local original = core.AccountView.GetVisibleCharacters
        core.AccountView.GetVisibleCharacters = function() return characters end
        scripts.OnTooltipSetUnit(env.GameTooltip)
        check(delayed and delayed:find("TOOLTIP_OWNED_APPEARANCE") and delayed:find("TOOLTIP_ACTIVE") and delayed:find("TOOLTIP_STABLE"))
        scripts.OnTooltipCleared()
        delayed = nil
        env.UnitIsPlayer = function() return true end
        scripts.OnTooltipSetUnit(env.GameTooltip)
        check(not delayed, "player excluded")
        env.UnitIsPlayer = function() return false end
        env.UnitReaction = function() return 5 end
        scripts.OnTooltipSetUnit(env.GameTooltip)
        check(not delayed, "friendly beast excluded")
        env.UnitReaction = function() return 4 end
        display = 999
        scripts.OnTooltipSetUnit(env.GameTooltip)
        display = 500
        pending()
        check(delayed:find("TOOLTIP_OWNED_APPEARANCE"), "neutral beast model settles")
        scripts.OnTooltipCleared()
        display = 999
        env.IsShiftKeyDown = function() return true end
        scripts.OnTooltipSetUnit(env.GameTooltip)
        pending()
        check(delayed:find("TOOLTIP_COMPARE_UNIT") and delayed:find("999") and delayed:find("500"), "compare IDs")
        env.IsShiftKeyDown = nil
        scripts.OnTooltipCleared()
        scripts.OnTooltipSetUnit(env.GameTooltip)
        pending()
        check(delayed == text("TOOLTIP_NO_MATCH"), "same family but different appearance")
        scripts.OnTooltipCleared()
        delayed = nil
        env.UnitCreatureFamily = function() return nil end
        env.UnitCreatureType = function() return "野兽" end
        display = nil
        scripts.OnTooltipSetUnit(env.GameTooltip)
        pending(); pending(); pending()
        check(delayed == text("TOOLTIP_NO_DISPLAY"), "beast without family or model")
        scripts.OnTooltipCleared()
        delayed = nil
        display = nil
        scripts.OnTooltipSetUnit(env.GameTooltip)
        guid, display = "another", 500
        pending()
        check(not delayed, "reject recycled mouseover")
        guid, display = "Creature-0-1-2-3-59139-ABC", nil
        scripts.OnTooltipSetUnit(env.GameTooltip)
        pending(); pending(); pending()
        check(delayed == text("TOOLTIP_INDIVIDUAL_UNKNOWN"), "59139 template miss cannot exclude individual")
        scripts.OnTooltipCleared()
        local pet = root.offlinePets.characters.alpha.active.items[1]
        pet.creatureID, pet.displayID = nil, 45171
        for _, template in ipairs({45138, 45172, 45171}) do
            local line = Tooltip.LineForUnit(Tooltip.LiveEnv(core, root, target, text), "mouseover",
                { reference = true, displayID = template })
            check(line == text("TOOLTIP_REFERENCE", text("TOOLTIP_ACTIVE")), "stable goat hint")
        end
        check(ns.PetSourceHint(pet).map == 376)
        pet.creatureID = 59139
        check(Tooltip.LineForUnit(Tooltip.LiveEnv(core, root, target, text), "mouseover",
            { reference = true, displayID = 45138 }) == text("TOOLTIP_OWNED_SPECIES", text("TOOLTIP_ACTIVE")))
        pet.creatureID, pet.displayID = 7001, 500
        env.UnitIsUnit = function(_, other) return other == "target" end
        display = nil
        scripts.OnTooltipSetUnit(env.GameTooltip)
        pending(); pending(); pending()
        check(delayed:find("TOOLTIP_OWNED_APPEARANCE"), "same target before template")
        scripts.OnTooltipCleared()
        env.UnitIsUnit = nil
        guid, display = "Creature-0-1-2-3-123-ABC", nil
        scripts.OnTooltipSetUnit(env.GameTooltip)
        pending(); pending(); pending()
        check(delayed and delayed:find("TOOLTIP_REFERENCE"), "NPC fallback explicitly marked")
        scripts.OnTooltipCleared()
        env.UnitReaction = function() return 5 end
        env.UnitIsUnit = function(_, other) return other == "pet" end
        scripts.OnTooltipSetUnit(env.GameTooltip)
        check(delayed == text("TOOLTIP_OWNED_SPECIES", text("TOOLTIP_ACTIVE")), "live pet without display")
        env.UnitReaction = nil
        env.UnitIsUnit = nil
        scripts.OnTooltipCleared()
        delayed = nil
        display = nil
        scripts.OnTooltipSetUnit(env.GameTooltip)
        display = 500
        pending()
        check(delayed and delayed:find("TOOLTIP_OWNED_APPEARANCE"), "late display")
        core.AccountView.GetVisibleCharacters = original
    end
    -- Real page: "All hunters" option, account table, filters, B-005 short name.
    core.Characters.FormatName = function(_, character, options)
        check(type(options) == "table" and options.nameMode == "short", "B-005: explicit short name")
        return "short:" .. character.name
    end
    if target == "Retail" then
        env.UnitClass = function() return "Hunter", "HUNTER" end
        ns.IsUnifiedPageReady = function() return true end
        local original = core.AccountView.GetVisibleCharacters
        core.AccountView.GetVisibleCharacters = function() return characters end
        state.guid = nil
        callback(env.GameTooltip, {})
        scripts.OnTooltipCleared()
        state.guid = "Creature-0-1-2-3-7002-ABC"
        pending()
        check(not delayed, "discard retry on tooltip reuse")
        state.guid = nil
        callback(env.GameTooltip, {})
        state.guid = "Creature-0-1-2-3-7002-ABC"
        env.UnitCreatureFamily = function() error("not ready") end
        pending()
        check(delayed and delayed:find("TOOLTIP_OWNED_SPECIES"), "delayed exact match without family")
        env.UnitCreatureFamily = function() return "Cat" end
        local wolf = root.offlinePets.characters.alpha.active.items[1]
        wolf.creatureID = 56524
        state.guid = "Creature-0-1-2-3-56524-ABCD"
        env.GameTooltip.NumLines = function() return 2 end
        env.GameTooltipTextLeft1 = { GetText = function() return "Longfang Howler" end }
        env.GameTooltipTextLeft2 = { GetText = function() return delayed end }
        callback(env.GameTooltip, { guid = state.guid })
        delayed = nil -- a later consumer replaced the text
        pending()
        check(delayed == text("TOOLTIP_OWNED_SPECIES", text("TOOLTIP_ACTIVE")), "restore 56524 after redraw")
        local restored = delayed
        scripts.OnTooltipCleared()
        scripts.OnShow(env.GameTooltip)
        delayed = nil
        env.GameTooltip.AddLine = function(_, value) delayed = value end
        env.GameTooltip.GetUnit = nil
        env.TooltipUtil = { GetDisplayedUnit = function() return "Longfang Howler", "mouseover" end }
        pending()
        check(delayed == restored, "displayed unit without a postcall")
        callback(env.GameTooltip, { guid = state.guid })
        env.GameTooltip.AddLine = function() error("duplicate") end
        pending()
        state.guid = "Vehicle-0-1-2-3-56524-ABCD"
        check(Tooltip.LineForUnit(tipEnv, "target") == text("TOOLTIP_OWNED_SPECIES", text("TOOLTIP_ACTIVE")), "vehicle beast exact")
        local rejected, reason, kind = ns.ReadTooltipTargetEvidence(nil, { guid = "GameObject-0-1-2-3-56524-ABCD" })
        check(not rejected and reason == "not-beast-unit" and kind == "GameObject", "object with same numeric ID rejected")
        check(Tooltip.LineForUnit(tipEnv, "target", { guid = "Vehicle-0-1-2-3-99999-ABC" }) == nil, "unrelated vehicle")
        env.TooltipUtil = nil
        wolf.creatureID = 7001
        env.C_Timer = nil
        local line
        env.GameTooltip = { AddLine = function(_, value) line = value end }
        callback(env.GameTooltip, { guid = "Creature-0-1-2-3-7002-ABC" })
        check(line and line:find("TOOLTIP_OWNED_SPECIES"), "post-call before GetUnit is available")
        line = nil
        state.guid = "Creature-0-1-2-3-7002-ABC"
        callback(env.GameTooltip, {})
        check(line and line:find("TOOLTIP_OWNED_SPECIES"), "mouseover fallback")
        state.guid = "Creature-0-1-2-3-90000-ABC"
        callback(env.GameTooltip, {})
        check(line and (line:find("TOOLTIP_FAMILY") or line:find("TOOLTIP_BEAST")), "family only")
        core.AccountView.GetVisibleCharacters = original
    end
    ns.CreateMaintenanceSettingsPanel = function() return 5 end
    local renderer = ns.CreateOfflinePetRenderer(core, text)
    local page = ns.OfflinePetPage.New(core, root, target, renderer, text)
    check(page:Start() and page:Start())
    local definition = core.AccountView._pages["yibo-beastpaths-offline-pets"]
    local container = env.CreateFrame("Frame")
    definition.Create(container, {})
    local ctx = { characters = characters }
    definition.Refresh(container, ctx)
    local main = container.ybpSurfaces.main
    check(main.characterSelect.options[1].value == renderer.ALL, "All hunters option first")
    check(main.characterSelect.options[2].label == "short:Alpha")
    check(not main.accountMode)
    if target == "Retail" then
        root.offlinePets.characters.gamma.observation.lockedSlots = { 4, 5 }
        main.characterSelect.onValueChanged("gamma")
        definition.Refresh(container, ctx)
        check(main.cards[2].entry.pet.emptyLock and main.cards[2].entry.pet.slotID == 4)
        check(main.cards[3].entry.pet.emptyLock and main.cards[3].entry.pet.slotID == 5)
    end
    main.characterSelect.onValueChanged(renderer.ALL)
    definition.Refresh(container, ctx)
    check(main.accountMode and #main.accountEntries == 5, "account table shows every pet")
    local shown = 0
    for _, row in ipairs(main.accountRows) do if row:IsShown() then shown = shown + 1 end end
    check(shown == 5)
    for _, card in ipairs(main.cards) do check(not card:IsShown(), "cards hidden in account view") end
    local first = main.accountEntries[1]
    check(renderer.AccountCell(first, "hunter") == "short:Alpha")
    local seen = byName.Seen
    for _, entry in ipairs(main.accountEntries) do if entry.pet.name == "Seen" then seen = entry end end
    check(renderer.AccountCell(seen, "captured"):find("ACCOUNT_CAPTURED_UNVERIFIED", 1, true), "unverified snapshot labelled")
    for _, entry in ipairs(main.accountEntries) do
        if entry.pet.name == "Wolfie" then check(renderer.AccountCell(entry, "duplicate") == "ACCOUNT_DUPLICATE(2)") end
        if entry.pet.name == "Seen" then check(renderer.AccountCell(entry, "duplicate") == "") end
    end
    main.familySelect.onValueChanged("Cat")
    definition.Refresh(container, ctx)
    check(#main.accountEntries == 2)
    main.search:InputText("beta")
    definition.Refresh(container, ctx)
    check(#main.accountEntries == 1 and main.accountEntries[1].pet.name == "Spot")
    main.search:InputText("nomatch")
    definition.Refresh(container, ctx)
    check(#main.accountEntries == 0 and main.headers[2].text == "STABLE_NO_MATCH")
    main.search:InputText(""); main.familySelect.onValueChanged("")
    -- Back to one hunter: table hidden, cards return.
    main.characterSelect.onValueChanged("beta")
    definition.Refresh(container, ctx)
    check(not main.accountMode)
    for _, row in ipairs(main.accountRows) do check(not row:IsShown()) end
    check(main.cards[1]:IsShown() and main.cards[1].entry.pet.name == "Spot")
    -- Both adapters expose the tooltip switch.
    do
        check(definition.settings.CreateSettingsPanel ~= ns.CreateMaintenanceSettingsPanel)
        local host = { createSection = function(parent) return env.CreateFrame("Frame", nil, parent) end,
            createText = function(parent) return core.UITheme:CreateText(parent, 12, {}, "LEFT") end,
            createCheckbox = function(parent, label) return core.UITheme:CreateCheckbox(parent, label) end }
        local row = env.CreateFrame("Frame"); row:SetWidth(600)
        local height = definition.settings.CreateSettingsPanel(row, host)
        local panel = row.yiboHunterPetsBusiness
        check(height == 96 + 8 + 5 and panel.check:GetChecked() == true)
        panel.check:Fire("OnClick")
        check(root.settings.tooltipOwned == false and panel.check:GetChecked() == false)
        definition.settings.CreateSettingsPanel(row, host)
        check(row.yiboHunterPetsBusiness == panel, "panel reused")
        panel.check:Fire("OnClick")
        check(root.settings.tooltipOwned == true)
    end
    check(root.offlinePets.characters.alpha.stable.items[1].name == "Kitty", "store untouched")
end
print("OfflinePetAccountSpec: " .. checks .. " checks passed")
