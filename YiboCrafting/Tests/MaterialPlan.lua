local boot = dofile("_NonRelease/CoreForever/Harness.lua")
local function Run(target, forever, locale)
    local currentName = "Maker"
    local env, core, fire, tick, load = boot(forever, nil, nil, function(e)
        e.TEST_GUID = "Player-1-Craft"
        e.UnitName = function() return currentName end
        e.UnitFullName = function() return currentName, "ProbeRealm" end
        e.GetProfessions = function() return nil, nil, 3 end
        e.GetLocale = function() return locale end
        e.GetProfessionInfo = function() return "First Aid", 1, 75, 75, nil, nil, 129 end
        e.IsLoggedIn = function() return true end
        e.GetItemInfo = function(id) return "Item" .. id, "item:" .. id end
        e.C_Item.GetItemInfo = e.GetItemInfo
        local methods = getmetatable(e.CreateFrame("Frame")).__index
        methods.Enable = function(frame) frame:SetEnabled(true) end
        methods.Disable = function(frame) frame:SetEnabled(false) end
        methods.IsVisible = methods.IsShown
    end)
    local clock = 100
    env.GetTime = function() return clock end
    local function Flush()
        for _ = 1, 20 do
            if #env.TEST_TIMERS == 0 then return end
            local delay = 0
            for _, timer in ipairs(env.TEST_TIMERS) do delay = math.max(delay, timer[1]) end
            clock = clock + delay
            tick()
        end
        local pending = env.TEST_TIMERS[1]
        local info = debug.getinfo(pending[2], "S")
        error("timer loop: " .. tostring(pending[1]) .. " " .. info.short_src .. ":" .. info.linedefined)
    end
    local function LoadAddon(name)
        for line in io.lines(name .. "/" .. name .. "_" .. target .. ".toc") do
            line = line:gsub("\r", ""):gsub("\\", "/")
            if line:match("%.lua$") then load(name .. "/" .. line, name) end
        end
        fire("ADDON_LOADED", name)
    end
    fire("ADDON_LOADED")
    fire("PLAYER_LOGIN")
    local maker = assert(core.Characters:RefreshCurrent())
    env.TEST_GUID, currentName = "Player-1-Alt", "Alt"
    local alt = assert(core.Characters:RefreshCurrent())
    env.TEST_GUID, currentName = "Player-1-Other", "Outside"
    local other = assert(core.Characters:RefreshCurrent())
    env.TEST_GUID, currentName = maker.id, "Maker"
    LoadAddon("YiboCrafting")
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD")
    Flush()
    local addon = env.YiboCrafting
    assert(addon.initialized)
    local context = { characters = { maker, alt }, scope = "all", surfaceAvailableWidth = 760,
        GetFieldVisible = function() return true end }
    local spellID, materialID = 3275, 2589
    local parent = env.CreateFrame("Frame")
    parent:SetSize(760, 470)
    if forever then
        assert(addon.Store:Commit(maker.id, 129, {
            [spellID] = {recipeID = spellID, name = "Linen Bandage", learned = true, observedAt = env.GetServerTime()},
        }, env.GetServerTime()))
        addon.AccountPage:Create(parent)
        parent.crafting.search:SetValue("item:1251")
        addon.AccountPage:Refresh(parent, context)
        parent.crafting.panel.rows[1]:Fire("OnClick")
    else
        local version = addon.RecipeCatalog.catalogVersion
        assert(addon.Store:ApplyRecipeSpellSnapshot(maker.id, 129, { [spellID] = true }, version, 1))
        assert(addon.Store:ApplyRecipeSpellSnapshot(alt.id, 129, { [spellID] = true }, version, 1))
        addon.AccountPage:RenderAccountPage(parent, context)
        parent = parent.recipeComparison
        parent.search:SetValue("item:1251")
        parent.search:Fire("OnEnterPressed")
        parent.details:Fire("OnClick")
    end
    local panel = assert(parent.recipeDetails)
    local controls = panel.materialControls
    assert(controls:IsShown(), "controls for recipe " .. panel.entry.id)
    if not forever then
        assert(not panel.materialPlan.crafter)
        controls.crafter.menu.buttons[2]:Fire("OnClick")
    end
    local function T(key, ...)
        return core.Locale:Get("YiboCrafting", "UI." .. key, ...)
    end
    local function Has(text)
        for _, line in ipairs(panel.detailLines) do
            local value = type(line) == "table" and line.text or line
            if value:find(text, 1, true) then return true end
        end
    end
    controls.quantity:InputText("4")
    assert(Has(T("PLAN_VAULT_REQUIRED")) and Has(T("MATERIAL_QUANTITY", "Item2589", 4)))
    LoadAddon("YiboVault")
    Flush()
    local vault = env.YiboVault
    assert(vault.initialized, table.concat(env.TEST_MESSAGES, "\n"))
    local queries, query = 0, vault.Items.Query
    vault.Items.Query = function(items, request)
        queries = queries + 1
        return query(items, request)
    end
    assert(Has(T("PLAN_BAG_GAP_UNKNOWN")), "late registration uses real Vault samples")
    local function Store(character, source, container, quantity)
        local records = quantity and { assert(vault.BuildItemRecord(source, character, container, 1, materialID, quantity)) } or {}
        vault:ReplaceLocation(character.id, source, tostring(container), records, { bagID = container })
    end
    Store(maker, "bags", 0, 2)
    Store(maker, "bank", -1, 6)
    Store(alt, "bags", 0, 5)
    Store(alt, "bank", -1, 7)
    Store(other, "bank", -1, 99)
    Store(maker, "mail", 0, 70)
    Flush()
    local name = core.Characters:FormatName(alt, { nameMode = "short", realmMode = "omit" })
    assert(Has(T("PLAN_BAG_GAP_UNKNOWN")), "a scanned bag alone cannot confirm total carried")
    assert(Has(T("PLAN_LOCATION", name, T("PLAN_BANK"), 7)) and Has(T("PLAN_LOCATION", name, T("PLAN_BAGS"), 5)))
    assert(not Has("99") and not Has("70") and not Has("Outside"))
    for _, bag in ipairs(vault:GetBagIDs()) do if bag ~= 0 then Store(maker, "bags", bag) end end
    Flush()
    assert(Has(T("PLAN_BAG_GAP", 2, 2)), "only the crafter's personal bags count toward the gap")
    local beforeCountChange = queries
    controls.quantity:InputText("1")
    assert(Has(T("PLAN_BAG_GAP", 2, 0)) and queries == beforeCountChange,
        "quantity changes immediately recalculate from the same snapshot")
    controls.quantity:InputText("0")
    assert(Has(T("PLAN_QUANTITY_INVALID")) and not Has(T("PLAN_BAG_GAP", 2, 0)))
    controls.quantity:InputText("4")
    if not forever then
        controls.crafter.menu.buttons[3]:Fire("OnClick")
        assert(Has(T("PLAN_BAG_GAP_UNKNOWN")), "changing the maker changes the coverage used")
        controls.crafter.menu.buttons[2]:Fire("OnClick")
    end
    vault:MarkLocationStale(maker.id, "bags", "0")
    vault:MarkLocationStale(alt.id, "bank", "-1")
    Flush()
    assert(Has(T("PLAN_STALE_BAG_GAP", 2, 2)) and Has(T("PLAN_STALE_LOCATION", name, T("PLAN_BANK"), 7)))
    local contracts = core.Contracts
    assert(contracts:Unregister("YiboVault", vault.Items.serviceRef))
    Flush()
    assert(Has(T("PLAN_VAULT_REQUIRED")))
    local old = assert(contracts:Register("YiboVault", {
        name = "vault.items", kind = "service", providerID = "YiboVault:inventory", version = { major = 1, minor = 2 },
        methods = {
            HasCapability = vault.Items.serviceDefinition.methods.HasCapability,
            Query = function(request)
                local result = assert(vault.Items:Query(request))
                for _, coverage in pairs(result.coverage.bags) do coverage.scanStatus = nil end
                return result
            end,
        },
    }))
    Flush()
    assert(Has(T("PLAN_BAG_GAP_UNKNOWN")) and Has(T("PLAN_STALE_LOCATION", name, T("PLAN_BANK"), 7)),
        "legacy Vault can show locations without claiming exact coverage")
    assert(contracts:Unregister("YiboVault", old))
    local incompatible = assert(contracts:Register("YiboVault", {
        name = "vault.items", kind = "service", providerID = "YiboVault:inventory", version = { major = 2, minor = 0 },
        methods = { Query = function() error("incompatible service must not be called") end },
    }))
    Flush()
    assert(Has(T("PLAN_VAULT_REQUIRED")))
    assert(contracts:Unregister("YiboVault", incompatible))
    local listeners = #core.Events._listeners.BUSINESS_CONTRACT_REGISTERED
    panel.back:Fire("OnClick")
    assert(not panel:IsShown() and #core.Events._listeners.BUSINESS_CONTRACT_REGISTERED == listeners - 1)
    print(target .. " " .. locale .. " MaterialPlan OK: actual Core, Crafting and Vault manifests")
end

for _, locale in ipairs({ "zhCN", "enUS" }) do
    Run("Mists", false, locale)
    Run("Forever", true, locale)
end
