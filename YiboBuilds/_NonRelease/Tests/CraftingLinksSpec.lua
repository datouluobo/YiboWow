local Boot = dofile("_NonRelease/CoreForever/Harness.lua")

local function Run(target, forever, locale)
    local characterName = "Wearer"
    local itemID, productID, recipeID, professionID, materialID = 1005, 2304, 2152, 165, 2318
    local itemLink = "|cffffffff|Hitem:1005:15:0:0|h[Item1005]|h|r"
    local env, core, fire, tick, load = Boot(forever, nil, nil, function(e)
        e.TEST_GUID = "Player-1-Wearer"
        e.UnitName = function() return characterName end
        e.UnitFullName = function() return characterName, "ProbeRealm" end
        e.GetInventoryItemID = function(_, slot) if slot == 5 then return itemID end end
        e.GetInventoryItemLink = function(_, slot) if slot == 5 then return itemLink end end
        e.GetProfessions = function() return 1 end
        e.GetProfessionInfo = function() return "Leatherworking", 1, 100, 150, nil, nil, professionID end
        e.IsLoggedIn = function() return true end
        e.GetLocale = function() return locale end
        e.GetItemInfo = function(id)
            id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)"))
            if id then return "Item" .. id, "item:" .. id, nil, nil, nil, nil, nil, nil, "INVTYPE_CHEST" end
        end
        e.C_Item.GetItemInfo = e.GetItemInfo
        local methods = getmetatable(e.CreateFrame("Frame")).__index
        methods.Enable = function(frame) frame:SetEnabled(true) end
        methods.Disable = function(frame) frame:SetEnabled(false) end
        methods.IsVisible = methods.IsShown
        local createFrame = e.CreateFrame
        e.CreateFrame = function(kind, ...)
            local frame = createFrame(kind, ...)
            if kind == "DressUpModel" then
                for _, key in ipairs({"SetUnit", "ClearModel", "TryOn", "SetFacing", "SetCamDistanceScale"}) do
                    frame[key] = function() end
                end
            elseif kind == "GameTooltip" then
                frame.SetInventoryItem = function() end
                frame.NumLines = function() return 0 end
            end
            return frame
        end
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
        error("timer loop")
    end
    local function LoadAddon(name)
        for line in io.lines(name .. "/" .. name .. "_" .. target .. ".toc") do
            line = line:gsub("\\", "/"):gsub("\r", "")
            if line:match("%.lua$") then load(name .. "/" .. line, name) end
        end
        fire("ADDON_LOADED", name)
    end
    fire("ADDON_LOADED")
    fire("PLAYER_LOGIN")
    local wearer = assert(core.Characters:RefreshCurrent())
    env.TEST_GUID, characterName = "Player-1-Maker", "Maker"
    local maker = assert(core.Characters:RefreshCurrent())
    assert(core.Characters:SetShortName(maker.id, "MK"))
    env.TEST_GUID, characterName = wearer.id, "Wearer"
    LoadAddon("YiboBuilds")
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD")
    Flush()
    local builds = env.YiboBuilds
    assert(forever and builds.initialized or builds.CoreIntegration and builds.CoreIntegration.initialized,
        table.concat(env.TEST_MESSAGES, "\n"))
    if not forever then
        local record = builds.Snapshot:EnsureCharacter(wearer)
        record.slots.primary = record.slots.primary or {}
        record.slots.primary.confirmedEquipment = {slots = {
            ["5"] = {itemID = itemID, itemLink = itemLink, enchantID = 15, gems = {}},
        }}
        record.slots.primary.observedEquipment = record.slots.primary.confirmedEquipment
    end
    core.AccountView:Toggle("builds")
    local view = core.AccountView.frame
    assert(not core.AccountView._pages.builds.lastError, core.AccountView._pages.builds.lastError)
    local panel = assert(view.instances.builds)
    if forever then
        local context = panel.context
        local resized = {characters = context.characters, fields = context.fields, scope = context.scope, surfaceAvailableWidth = 1040}
        builds.AccountPage:Refresh(panel, resized)
        panel.doll.slots[5]:Fire("OnClick")
        local function CheckDetailOnRight()
            local _, _, _, gearLeft, gearTop = panel.scroll:GetPoint(1)
            local _, _, _, detailLeft, detailTop = panel.detailScroll:GetPoint(1)
            assert(panel.detailScroll:IsShown() and panel.scroll:IsShown() and panel.doll:IsShown())
            assert(gearTop == detailTop and detailLeft > gearLeft + panel.doll:GetWidth())
            assert(panel.slotDetail:GetParent() == panel.detailScroll and panel.scroll:GetVerticalScroll() == 0)
        end
        CheckDetailOnRight()
        resized.surfaceAvailableWidth = 730
        builds.AccountPage:Refresh(panel, resized)
        assert(panel.roster.picker:IsShown() and not panel.roster:IsShown())
        CheckDetailOnRight()
        resized.surfaceAvailableWidth = 420
        builds.AccountPage:Refresh(panel, resized)
        assert(panel.detailScroll:IsShown() and not panel.scroll:IsShown() and not panel.doll:IsShown())
        panel.slotDetail.close:Fire("OnClick")
        assert(not panel.detailScroll:IsShown() and panel.scroll:IsShown() and panel.doll:IsShown())
        resized.surfaceAvailableWidth = 1040
        builds.AccountPage:Refresh(panel, resized)
        panel.doll.slots[5]:Fire("OnClick")
        CheckDetailOnRight()
    else
        panel.buildsSelectedEquipmentSlot = 5
        builds.AccountPage.Refresh(panel, panel.buildsContext)
    end
    local detail = forever and panel.slotDetail or panel.buildsEquipment.detail.body
    assert(detail:IsShown() and not detail.craftingLinks, "equipment details work without Crafting")

    LoadAddon("YiboCrafting")
    fire("PLAYER_LOGIN")
    local crafting = env.YiboCrafting
    assert(crafting.initialized, table.concat(env.TEST_MESSAGES, "\n"))
    if forever then
        env.TEST_GUID, characterName = maker.id, "Maker"
        core.Characters:RefreshCurrent()
        fire("SKILL_LINES_CHANGED")
        Flush()
        assert(crafting.Store:Commit(maker.id, professionID, {
            [recipeID] = {recipeID = recipeID, name = "Light Armor Kit", learned = true, observedAt = env.GetServerTime()},
        }, env.GetServerTime()))
        env.TEST_GUID, characterName = wearer.id, "Wearer"
        core.Characters:RefreshCurrent()
    else
        assert(crafting.Store:ApplyRecipeSpellSnapshot(maker.id, professionID, {[recipeID] = true},
            crafting.RecipeCatalog.catalogVersion, 1))
    end
    LoadAddon("YiboVault")
    local vault = env.YiboVault
    for _, bagID in ipairs(vault:GetBagIDs()) do
        vault:ReplaceLocation(maker.id, "bags", tostring(bagID), {}, {bagID = bagID})
    end
    crafting.RecipeService:NotifyChanged()
    Flush()
    local links = assert(detail.craftingLinks, table.concat(env.TEST_MESSAGES, "\n"))
    local row = links.rows[1]
    assert(links:IsShown() and row.product:GetText() == "Item" .. productID)
    assert(row.makers:GetText():find("MK", 1, true) and not row.makers:GetText():find("Maker", 1, true))
    assert(not row.makers:GetText():find("Wearer", 1, true))

    core.AccountView:GetSettings().pages.crafting = false
    row.button:Fire("OnClick")
    assert(core.AccountView.activePageID == "builds" and not view.instances.crafting)
    core.AccountView:GetSettings().pages.crafting = true
    row.button:Fire("OnClick")
    assert(not core.AccountView._pages.crafting.lastError, core.AccountView._pages.crafting.lastError)
    local page = assert(view.instances.crafting, table.concat(env.TEST_MESSAGES, "\n"))
    local recipe = assert((forever and page or page.recipeComparison).recipeDetails, table.concat(env.TEST_MESSAGES, "\n"))
    assert(recipe:IsShown() and recipe.entry.id == recipeID and recipe.materialPlan.crafter == maker.id)
    local expectedGap = core.Locale:Get("YiboCrafting", "UI.PLAN_BAG_GAP", 0, 1)
    local lines = {}
    for _, line in ipairs(recipe.detailLines) do
        lines[#lines + 1] = type(line) == "table" and line.text or line
    end
    local details = table.concat(lines, "\n")
    assert(details:find("Item" .. materialID, 1, true) and details:find(expectedGap, 1, true), details)

    assert(core.AccountView:GoBack() and core.AccountView.activePageID == "builds")
    assert(core.Contracts:Unregister("YiboCrafting", crafting.RecipeService.ref))
    assert(core.Contracts:Register("YiboCrafting", {
        name = "crafting.recipes", kind = "service", providerID = "YiboCrafting:recipes",
        version = {major = 2, minor = 0}, methods = {LookupProducts = function() error("incompatible service called") end},
    }))
    Flush()
    assert(detail:IsShown() and not links:IsShown(), "incompatible or removed provider leaves equipment details available")
    print("Builds Crafting links passed: " .. target .. " " .. locale)
end

for _, locale in ipairs({"zhCN", "enUS"}) do
    Run("Mists", false, locale)
    Run("Forever", true, locale)
end
