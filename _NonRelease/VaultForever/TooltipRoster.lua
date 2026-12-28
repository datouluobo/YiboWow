return function(Boot, Check)
    local saved, directory
    local function login(id, realm, faction, quantity, forever)
        local e, c, v, fire, flush, data = Boot(saved, directory, nil, forever, function(client)
            client.TEST_GUID = "Player-" .. id
            client.UnitName = function() return id, "Test" end
            client.UnitFullName = function() return id, realm end
            client.GetRealmName = function() return realm end
            client.UnitFactionGroup = function() return faction, faction end
        end)
        if quantity then data.bags[0][2] = { itemID = 2770, stackCount = quantity } end
        fire("PLAYER_ENTERING_WORLD"); flush()
        saved, directory = v.Copy(v.db), c.Defaults:Copy(c.Database:GetDB())
        return e, c, v, fire, flush, data
    end

    login("First", "", "Alliance", 7, true)
    login("Second", "", "Horde", 12, true)
    login("Active", "Legacy", "Alliance", nil, true)
    local e, c, v, fire, flush, data = login("Active", "", "Alliance", nil, true)
    Check(c.Characters:GetCurrent().realm == "Legacy" and v.db.settings.tooltipRealmScope == "current",
        "empty live realm retains historical realm and current preference")
    local tip = e.GameTooltip
    tip:SetHeight(100)
    local function inventory(expected)
        local values = {}
        for _, line in ipairs(tip.lines) do
            if line.value then values[#values + 1] = line.value:match("|cff20e070(%d+)|r") end
        end
        table.sort(values)
        Check(table.concat(values, ",") == expected, "header and owner totals: " .. table.concat(values, ","))
    end
    local function native(expected)
        tip:Fire("OnTooltipCleared")
        tip:SetHyperlink("item:2770")
        tip:Fire("OnTooltipSetItem")
        inventory(expected)
    end
    e.SlashCmdList.YIBOVAULT("open"); flush()
    local page = c.AccountView.frame.instances["vault-items"]
    page.search:SetValue("2770", true); flush()
    Check(#page.renderedRecords == 2, "search sees both offline owners")
    page.grid[1]:Fire("OnEnter"); flush()
    inventory("12,19,7")
    page.grid[1]:Fire("OnLeave")
    function tip:GetItem() return "Item", self.link end
    native("12,19,7")
    data.bags[0][2] = { itemID = 2770, stackCount = 2 }
    fire("BAG_UPDATE_DELAYED"); flush()
    native("12,2,21,7")
    c.AccountView:SetCharacterHidden("Player-Second", true)
    native("2,7,9")
    c.AccountView:SetCharacterHidden("Player-Second", false)
    native("12,2,21,7")
    Check(v.AccountPage:Status("bank", e.TEST_GUID) == "bank_pending", "unvisited bank remains pending")
    for key, label in pairs({ HERBS = "草药包", MINING = "矿石包", SKINNING = "剥皮包", LEATHER = "皮革包" }) do
        Check(v:T("CAPACITY.GATHERING_" .. key, "1/2") == label .. " 1/2", "short gathering label " .. key)
    end

    saved, directory = nil, nil
    login("First", "Other", "Alliance", 7, false)
    login("Second", "Home", "Horde", 12, false)
    local _, _, mop = login("Active", "Home", "Alliance", nil, false)
    local scope = mop.AccountPage:GetTooltipScope()
    Check(#scope.characterIDs == 2 and mop.Items:Query({ scope = scope, itemID = 2770 }).totals.totalQuantity == 12,
        "Mists current realm still filters by realm, not faction")
    mop.db.settings.tooltipRealmScope = "all"
    scope = mop.AccountPage:GetTooltipScope()
    Check(#scope.characterIDs == 3 and mop.Items:Query({ scope = scope, itemID = 2770 }).totals.totalQuantity == 19,
        "Mists explicit all realms")
    for _, forever in ipairs({ true, false }) do
        for _, missing in ipairs({ "target-features", "character-order" }) do
            local client, _, addon = Boot(nil, nil, function(_, core)
                local has = core.HasCapability
                core.HasCapability = function(self, key, version) return key ~= missing and has(self, key, version) end
            end, forever)
            Check(not addon.initialized and not addon.db and #client.TEST_MESSAGES > 0, "stop before writes: " .. missing)
        end
    end
end
