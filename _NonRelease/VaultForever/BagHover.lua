return function(Boot, Check)
    local e, c, v, fire, flush = Boot(nil, nil, function(client)
        local tip = client.GameTooltip
        tip.name = "GameTooltip"
        for i = 1, 15 do
            local index = i
            client["GameTooltipTextLeft" .. i] = { GetText = function()
                local line = tip.lines[index]
                return line and (line.label or line.text)
            end }
        end
        function tip:RefreshData()
            self:SetHyperlink(self.link)
            for i = 1, 6 do self:AddLine("Other addon " .. i) end
        end
        client.hooksecurefunc = function(object, method, callback)
            local original = object[method]
            object[method] = function(self, ...) original(self, ...); callback(self, ...) end
        end
        local bags = client.C_Container
        local slots, free, item = bags.GetContainerNumSlots, bags.GetContainerNumFreeSlots, bags.GetContainerItemInfo
        bags.GetContainerNumSlots = function(id) if id == 5 then return 4 end return slots(id) end
        bags.GetContainerNumFreeSlots = function(id) if id == 5 then return 2, 1024 end return free(id) end
        bags.GetContainerItemInfo = function(id, slot)
            if id == 5 and slot <= 2 then return { itemID = 42, stackCount = 20 } end
            return item(id, slot)
        end
    end)
    fire("PLAYER_ENTERING_WORLD"); flush()
    e.SlashCmdList.YIBOVAULT("open"); flush()
    local page, tip = c.AccountView.frame.instances["vault-items"], e.GameTooltip
    tip:SetHeight(100)
    local header = v:T("TEXT.CFF20E070_YIBO_R_ACCOUNT_INVENTORY_02CF83")
    local function rows()
        local headers, owners, locations = 0, 0, 0
        for _, line in ipairs(tip.lines) do
            if line.label == header and line.value:find("|cff20e07043|r", 1, true) then headers = headers + 1
            elseif line.label and line.value:find("|cff20e07043|r", 1, true) then owners = owners + 1 end
            if line.text == tip:GetOwner().locationText then locations = locations + 1 end
        end
        return headers .. "/" .. owners .. "/" .. locations
    end
    local function hover(tile)
        tile:Fire("OnEnter")
        Check(rows() == "1/1/1", "native entry header/character/location: " .. rows())
        tip:Fire("OnTooltipCleared")
        tip:SetHyperlink(tip.link)
        tip:AddLine("Other addon")
        flush()
        Check(rows() == "1/1/1" and tip.lines[2].text == "Other addon", "after native redraw: " .. rows())
        tip:RefreshData(); flush()
        Check(rows() == "1/1/1" and tip.lines[7].text == "Other addon 6", "silent RefreshData preserves other lines")
        tip:Fire("OnTooltipSetItem"); flush()
        Check(rows() == "1/1/1", "item hook does not duplicate rows")
        tip:RefreshData()
        tile:Fire("OnLeave"); flush()
        Check(not tip:IsShown() and #tip.lines == 7, "no deferred writes after leave")
    end
    local tile
    for _, cell in ipairs(page.grid) do if cell.record and cell.record.itemID == 42 then tile = cell end end
    hover(tile)
    e.Enum.BagIndex.ReagentBag = nil
    v.AccountPage:Refresh(page, page.context)
    local mining = v:T("CAPACITY.GATHERING_MINING", ""):gsub("%s+$", "")
    Check(page.occupancyCells[3]:GetText():find(mining, 1, true) and page.container.options[4].label:find("INV_Pick_02", 1, true), "saved mining label and selector glyph")
    page.search:SetValue("42", true); flush()
    Check(#page.renderedRecords == 2, "ordinary and mining stacks must split: " .. #page.renderedRecords)
    Check(page.grid[1].count:GetText() == "3" and page.grid[2].count:GetText() == "40"
        and page.grid[2].sourceLabel:GetText():find(mining, 1, true), "visible mining location and separate sums")
    function tip:GetItem() return "Item", self.link end
    hover(page.grid[2])
    Check(not v:GatheringType(5, nil) and not v:GatheringType(5, { completedScan = true,
        location = { bagID = 5 }, capacity = { totalSlots = 4, bagType = 1 } })
        and not v:GatheringType(4, { capacity = { bagType = 1024 } }), "no evidence, unrelated family or ordinary slot")
    for _, setting in ipairs({ "tooltipEnabled", "hiddenTooltipItems" }) do
        if setting == "tooltipEnabled" then v.db.settings[setting] = false else v.db.settings[setting] = { [42] = true } end
        page.grid[2]:Fire("OnEnter"); flush()
        Check(rows() == "0/0/1", "honor " .. setting)
        page.grid[2]:Fire("OnLeave")
        v.db.settings[setting] = nil
    end
end
