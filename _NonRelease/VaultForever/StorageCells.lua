-- Use the actual Core input, Vault page and both badge listeners. Only the
-- native item cache, recipe knowledge and appearance decisions are fixtures.
return function(Boot, Check)
    local e, c, v, fire, drain, data = Boot()
    local methods = getmetatable(e.UIParent).__index
    function methods:GetFont() return "fixture" end
    function methods:SetAtlas(value) self.atlas = value end
    function methods:SetTexCoord(...) self.coords = { ... } end
    e.hooksecurefunc = function() end
    local ready = false
    local info = e.GetItemInfo
    e.GetItemInfo = function(id) if id ~= 3661 or ready then return info(id) end end
    e.C_Item.RequestLoadItemDataByID = function() end
    data.bags[0][3] = { itemID = 42, stackCount = 17 }
    e.YiboCrafting = {
        Store = { db = { settings = { badgeCorner = "TOPLEFT" } } },
        MerchantRecipes = {
            Find = function(_, id) return id == 42 and id end,
            Summarize = function() return "learned" end,
        },
    }
    local function Load(path, addon)
        local chunk = assert(loadfile(path))
        setfenv(chunk, e); chunk("fixture", addon)
    end
    Load("YiboCrafting/Common/MerchantRecipeDisplay.lua")
    e.YiboCrafting.MerchantRecipeDisplay:Install()
    fire("PLAYER_ENTERING_WORLD"); drain()
    e.SlashCmdList.YIBOVAULT("open"); drain()
    local page = c.AccountView.frame.instances["vault-items"]
    local function Cell(id)
        for _, tile in ipairs(page.grid) do
            if tile.publishedItemID == id then return tile end
        end
        error("missing visible cell: " .. id)
    end
    local recipe = Cell(42)
    Check(recipe.countPoint == "TOPRIGHT" and recipe.icon.coords[1] == 0.08 and #page.renderedRecords == 4,
        "recipe drawn on first browse paint, icon cropped and stacks separate")
    page.search:SetFocus(); page.search:InputText("42"); drain()
    recipe = Cell(42)
    Check(recipe.count:GetText() == "20" and #page.renderedRecords == 1 and recipe.record.quantity ~= 20
        and recipe.countPoint == "TOPRIGHT", "search aggregates labels without rewriting a real stack")
    page.search.clearButton:Fire("OnClick")
    Check(not page.searchResults and page.tabs.bags:IsShown(), "clear restores browse before queued timers run")
    drain()
    Check(#page.renderedRecords == 4 and not page.search:HasFocus(), "clear restores stacks")
    page.tabs.equipment:Fire("OnClick"); drain()
    local gear = Cell(271666)
    local tm = { Core = c, Target = {}, Settings = { BadgeCorner = function() return "TOPLEFT" end },
        Collection = { After = function(_, delay, callback) e.C_Timer.After(delay, callback); return true end },
        Crafting = { Install = function() end, Icon = function(_, id)
            if id == 271666 or (id == 3661 and ready) then return "common-icon-redx" end
        end },
    }
    Load("YiboTransmog/Common/ItemHooks.lua", tm)
    local hooks = tm.ItemHooks
    -- Exclude unrelated native bag, merchant, tooltip and world event hooks.
    hooks.frame = true
    hooks.InstallIcons, hooks.InstallBagHook, hooks.InstallMerchant = function() end, function() end, function() end
    hooks:Install(); drain()
    Check(hooks.badges[gear]:IsShown() and gear.countPoint == "TOPRIGHT", "late listener receives visible equipment")
    page.search:InputText("3661"); drain()
    local pending = Cell(3661)
    Check(not hooks.badges[pending] or not hooks.badges[pending]:IsShown(), "uncached equipment clears old badge")
    ready = true
    fire("GET_ITEM_INFO_RECEIVED", 3661, true); drain()
    Check(hooks.badges[pending]:IsShown() and pending.countPoint == "TOPRIGHT"
        and pending.itemLabel:GetText() == "NativeItem3661", "late item event repaints same search cell without hover")
    page.search:InputText("none"); drain()
    Check(not pending.publishedItemID and not hooks.badges[pending]:IsShown(), "hidden cells release binding")
    page.search:InputText("42"); page.search.clearButton:Fire("OnClick"); drain()
    Check(page.tabs.equipment.state == "selected" and not page.searchResults and Cell(3661).countPoint == "TOPRIGHT",
        "delayed refresh cannot revive cleared search and shown cells rebind")
end
