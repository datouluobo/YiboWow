-- Real Core dispatch, both target catalogs, both renderers and native collection mocks.
return function(M, Boot, Count)
    _G.Menu, _G.ProfessionsFrame, _G.TradeSkillFrame = nil, nil, nil
    for _, target in ipairs({ "Forever", "Mists" }) do
        local forever = target == "Forever"
        local item, product = forever and 2408 or 72013, forever and 2312 or 71984
        local addon, core, world = Boot(target, { initialized = false })
        dofile("YiboCore/Runtime/Events.lua")
        local events = core.Events
        M.AddAppearance(world, 1, 9900, { { id = 9901, itemID = product, subclassID = 4 } })
        world.items[item] = { classID = 9, cached = true }
        world.items[263512] = { classID = 0, cached = true }
        local function Start()
            core.IsInitialized = function() return true end
            core:Fire("CORE_READY")
            M.RunTimers()
        end
        if not forever then Start() end
        local craft = { NAME = "YiboCrafting", Store = { db = { settings = { badgeCorner = "TOPRIGHT" } } } }
        _G.YiboCrafting = craft
        core.Characters.GetAllCached = function() return { core.character } end
        core.DataDomains = { Get = function() return { state = "known", data = { professions = {
            { id = 164 }, { id = 165 }, { id = 185 } } } } end }
        core.ItemResolver = { Parse = function(_, link) return { { itemID = tonumber(link:match("item:(%d+)")) } } end }
        local get = core.Locale.Get
        core.Locale.Get = function(self, owner, key, ...)
            if owner == craft.NAME then return key end
            return get(self, owner, key, ...)
        end
        dofile("YiboCrafting/" .. target .. "/RecipeCatalog.lua")
        if not forever then dofile("YiboCrafting/Mists/TeachingItems.lua") end
        dofile("YiboCrafting/Common/MerchantRecipes.lua")
        dofile("YiboCrafting/Common/MerchantRecipeDisplay.lua")
        local display, learned = craft.MerchantRecipeDisplay, true
        craft.MerchantRecipes:Configure(craft.RecipeCatalog.professions or craft.RecipeCatalog,
            function(entry, spell) return entry.teachingItems or (craft.MistsTeachingItems and craft.MistsTeachingItems[spell]) end,
            function() return learned and "learned" or "unlearned" end)
        M.equal(assert(craft.MerchantRecipes:Find(item)).productID, product, target .. " unique product")
        local tip = GameTooltip
        tip.NumLines = function(self) return #self.lines end
        local add = tip.AddLine
        tip.AddLine = function(self, text, r, g, b) add(self, text, r or 1, g or 1, b or 1) end
        local cell = M.NewRegion("Button")
        cell.IsForbidden = function() return false end
        local host, update, current = cell, nil, item
        if forever then
            dofile("YiboCrafting/Forever/BagRecipeDisplay.lua")
            local painters = {}
            EUI_Bags = { RegisterItemOverlayIcon = function(name, callback) painters[name] = callback end }
            host = M.NewRegion("Frame", cell)
            cell._textOverlay = host
            local data = {}
            update = function(id)
                data.info = id and { itemID = id }
                painters.YiboCrafting(cell, data)
            end
        else
            dofile("YiboCrafting/Mists/AuctionRecipeDisplay.lua")
            AuctionFrame, BrowseButton1, BrowseButton1Item = M.NewRegion("Frame"), M.NewRegion("Button"), cell
            BrowseScrollFrame, NUM_BROWSE_TO_DISPLAY = {}, 1
            FauxScrollFrame_GetOffset = function() return 3 end
            GetAuctionItemLink = function() return nil end
            GetAuctionItemInfo = function(_, i) assert(i == 4); return unpack({ [17] = current }, 1, 17) end
            AuctionFrameBrowse_Update = function() end
            update = function(id) current = id; AuctionFrameBrowse_Update() end
        end
        display:Install()
        update(item)
        local learning = assert(host.children[1])
        M.equal(learning.icon.atlas, "common-icon-checkmark", "learning first paint")
        if forever then Start() end
        local appearance = assert(host.children[2], target .. " missing product")
        M.check(appearance.shown and appearance.icon.atlas == "common-icon-redx", target .. " learned / appearance missing")
        M.check(appearance.points[1][1] ~= learning.points[1][1], "two anchors")
        local changes = 0
        events:Register("RECIPE_PRODUCT_CELL_CHANGED_V1", function() changes = changes + 1 end)
        for i = 1, 50 do update(item) end
        M.equal(changes, 0, "unchanged repaints do not rebroadcast")
        tip:SetHyperlink(M.ItemLink(item))
        M.equal(Count(tip, "MERCHANT_RECIPE_HEADER"), 1, "one learning summary")
        M.equal(Count(tip, "制成品账号外观：未收集"), 1, "one product line")
        learned, world.owned[9901] = false, true
        update(item)
        M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
        M.RunTimers()
        M.check(learning.icon.atlas == "common-icon-redx" and appearance.icon.atlas == "common-icon-checkmark", "independent reversal")
        addon.Settings:Set("merchantBadge", false)
        M.RunTimers()
        M.check(not appearance.shown and learning.shown, "badge preference independent")
        tip:SetHyperlink(M.ItemLink(item))
        M.equal(Count(tip, "制成品账号外观：已收集"), 1, "tooltip remains enabled")
        addon.Settings:Set("merchantBadge", true)
        addon.Store.db.settings.badgeCorner = "TOPRIGHT"
        M.RunTimers()
        M.check(appearance.shown and appearance.points[1][1] ~= "TOPRIGHT", "same-corner collision")
        local getInfo = C_TransmogCollection.GetItemInfo
        C_TransmogCollection.GetItemInfo = function(id) if id ~= product then return getInfo(id) end end
        world.items[product].cached = false
        M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
        M.RunTimers()
        tip:SetHyperlink(M.ItemLink(item))
        M.check(not appearance.shown and Count(tip, "制成品账号外观") == 0, "pending is not missing")
        C_TransmogCollection.GetItemInfo = getInfo
        world.items[product].cached = true
        M.FireEvent("ITEM_DATA_LOAD_RESULT", product, true)
        M.RunTimers()
        M.check(appearance.shown and Count(tip, "制成品账号外观：已收集") == 1, "late data fills current cell and tooltip")
        tip:SetHyperlink(M.ItemLink(501))
        M.check(Count(tip, "制成品账号外观") == 0, "recycled tooltip")
        if forever then
            update(263513)
            M.check(learning.shown and not appearance.shown, "cooking: learning only")
            update(item)
        end
        if not forever then
            AuctionatorItemKeyCellTemplateMixin = { Populate = function() end }
            display:Install()
            local row = M.NewRegion("Frame")
            AuctionatorItemKeyCellTemplateMixin.Populate(row, { itemLink = M.ItemLink(72013) })
            M.check(row.children[1].shown and row.children[2].shown and row.children[1].points[1][4] ~= row.children[2].points[1][4], "Auctionator row marks separate")
            AuctionatorItemKeyCellTemplateMixin.Populate(row, {})
            M.check(not row.children[1].shown and not row.children[2].shown, "Auctionator row release")
            AuctionatorItemKeyCellTemplateMixin = nil
        end
        update(nil)
        M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
        M.RunTimers()
        M.check(not appearance.shown and not learning.shown, "cleared before queued work")
        local tile = M.NewRegion("Button")
        addon.Store.db.settings.badgeCorner = "BOTTOMRIGHT"
        events:Fire("MAIL_ITEM_CELL_CHANGED_V1", tile, item, function(_, point) tile.corner = point end)
        local mailMark = assert(tile.children[2])
        M.check(mailMark.shown and mailMark.points[1][1] ~= tile.corner and mailMark.points[1][1] ~= "BOTTOMRIGHT", "mail quantity clear")
        events:Fire("MAIL_ITEM_CELL_CHANGED_V1", tile, nil)
        M.check(not mailMark.shown and not tile.children[1].shown, "mail unbound")
        _G.EUI_Bags, _G.YiboCrafting = nil, nil
    end
end
