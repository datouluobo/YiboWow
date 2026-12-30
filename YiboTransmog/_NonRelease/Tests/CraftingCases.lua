-- Runs inside HintsSpec with its actual collection index and tooltip hooks.
local function Node(data)
    local node = { data = data, children = {} }
    function node:GetNodes() return self.children end
    function node:GetData() return self.data end
    function node:GetRootNode() return self end
    function node:IsEmpty() return #self.children == 0 end
    function node:IsCollapsed() return self.closed end
    function node:SetCollapsed(value) self.closed = value end
    function node:Remove(child) assert(table.remove(self.children) == child) end
    function node:Insert(value)
        local child = Node(value)
        table.insert(self.children, child)
        return child
    end
    return node
end

return function(M, Boot, Count)
    for _, target in ipairs({ "Forever", "Retail", "Mists" }) do
        ProfessionsFrame, TradeSkillFrame = nil, nil
        local addon, _, world = Boot(target)
        -- A leather wearer crafting plate, including an already owned source.
        world.items[501].subclassID = 4
        world.items[502].subclassID, world.items[503].subclassID = 4, 4
        M.FireEvent("PLAYER_ENTERING_WORLD")
        M.RunTimers()
        addon.Hints:OnSettingsChanged()
        local craft, hooks = addon.Crafting, addon.ItemHooks
        local page, output, row = M.NewRegion("Frame"), M.NewRegion("Button"), M.NewRegion("Button")
        output.Icon = output:CreateTexture()
        output.Icon:SetSize(64, 60)
        row:SetSize(300, 20)
        row.Label, row.Count = row:CreateFontString(), row:CreateFontString()
        row.Label:SetWidth(240)
        row.Label.GetLeft = function() return 48 end
        row.Count:SetText("[12]")
        local pct = row:CreateFontString()
        pct:SetText("100%")
        pct.GetLeft = function() return 260 end
        row.GetRegions = function() return row.Label, row.Count, pct end
        row.GetRight = function() return 300 end
        local menu, filters, dropdown = nil, {}, {}
        Menu = { ModifyMenu = function(tag, callback)
            M.equal(tag, "MENU_PROFESSIONS_FILTER", "native menu tag")
            M.check(not menu, "installed once")
            menu = callback
        end }
        -- #502 is already owned, although the other source #503 is missing.
        local items = { 501, 503, 505, 507, 508, 9999, 502 }
        if target == "Mists" then
            M.equal(hooks.BadgeIcon(505), nil, "non-crafting restricted BoP unchanged")
            M.equal(hooks.BadgeIcon(501), hooks.RESTRICTED_ICON, "non-crafting restricted owned distinct")
        end
        local source, box, list, init, enter = Node(), {}, {}, nil, nil
        EventRegistry = { RegisterCallback = function(_, event, fn, owner)
            M.equal(event, "Professions.RecipeListOnEnter", "native hover notification")
            enter = function(button) fn(owner, button) end
        end }
        local category = source:Insert({ categoryInfo = {} })
        for i in ipairs(items) do category:Insert({ recipeInfo = { recipeID = i, name = "long" } }) end
        if target ~= "Mists" then
            ProfessionsFrame = { CraftingPage = page }
            Professions = { GetHighestLearnedRecipe = function(info) return info end, SetDefaultFilters = function() end }
            C_TradeSkillUI = { GetRecipeOutputItemData = function(id) return { hyperlink = M.ItemLink(items[id]) } end }
            ScrollUtil = { AddInitializedFrameCallback = function(_, fn) init = fn end }
            ScrollBoxConstants, CreateTreeDataProvider = {}, Node
            box.provider = source
            function box:GetDataProvider() return self.provider end
            function box:SetDataProvider(value) self.provider = value end
            function box:ForEachFrame(fn)
                local branch = self.provider.children[1]
                if branch then fn(row, branch.children[1]) end
            end
            list.ScrollBox, list.FilterDropdown, list.NoResultsText = box, dropdown, M.NewRegion("Frame")
            function list:GetPreviousRecipeID() return 1 end
            function list:SelectRecipe(info) self.selected = info end
            function list:ClearSelectedRecipe() self.selected = nil end
            page.RecipeList = list
            page.SchematicForm = { OutputIcon = output, Init = function() end, GetRecipeInfo = function() return list.selected end }
            page.Refresh, page.ValidateControls = function() end, function() end
        else
            TradeSkillFrame, TradeSkillSkillIcon = page, output
            page.FilterDropdown, page.selectedSkill = dropdown, 1
            TradeSkillListScrollFrame, TradeSkillHighlightFrame = {}, M.NewRegion("Frame")
            TRADE_SKILLS_DISPLAYED, TRADE_SKILL_HEIGHT = 1, 16
            TradeSkillSkill1, TradeSkillSkill1Text, TradeSkillTypeColor = row, row.Label, {}
            row.count, row.skillup, row.SubSkillRankBar = row.Count, M.NewRegion("Button"), M.NewRegion("Frame")
            row.skillup.countText = M.NewRegion("FontString")
            row.skillup.GetLeft = function() return 272 end
            local function Noop() end
            row.LockHighlight, row.UnlockHighlight, row.ClearNormalTexture, row.GetHighlightTexture = Noop, Noop, Noop, Noop
            TradeSkillDetailScrollFrame = M.NewRegion("Frame")
            TradeSkillCreateButton = { Disable = function(button) button.disabled = true end }
            TradeSkillCreateAllButton = { Disable = TradeSkillCreateButton.Disable }
            function row:GetID() return self.index or 1 end
            function row:SetID(index) self.index = index end
            GetNumTradeSkills = function() return #items end
            GetTradeSkillInfo = function() return "long", "easy", 12 end
            GetTradeSkillItemLink = function(i) return M.ItemLink(items[i]) end
            GetTradeSkillSelectionIndex = function() return page.selectedSkill end
            TradeSkillFrame_SetSelection = function(i) page.selectedSkill = i end
            TradeSkillFrame_Update = function() row:SetID(1); row:Show() end
            FauxScrollFrame_Update = function(_, n) box.size = n end
            FauxScrollFrame_GetOffset = function() return 0 end
        end
        craft:Install(); craft:Install(); M.RunTimers()
        menu(dropdown, { CreateCheckbox = function(_, label, checked, click)
            filters[#filters + 1] = { label = label, checked = checked, click = click }
        end })
        M.equal(#filters, 2, "two sibling filters")
        M.equal(filters[1].label, "外观未入藏", "appearance label")
        M.equal(filters[2].label, "当前来源未入藏", "source label")
        local function Verify(active, expected)
            M.RunTimers()
            for i, filter in ipairs(filters) do M.equal(filter.checked(), active == i, "exclusive check") end
            if not active then
                if init then M.equal(box.provider, source, "restore native tree")
                else M.check(not craft.indices and row:GetID() == 1, "restore native skills") end
                return
            end
            local ids = {}
            if init then
                for _, branch in ipairs(box.provider.children) do
                    for _, child in ipairs(branch.children) do ids[#ids + 1] = child.data.recipeInfo.recipeID end
                end
            else
                ids = craft.indices
                M.equal(box.size, #ids, "scroll count")
                if ids[1] then M.equal(row:GetID(), ids[1], "visible skill") end
            end
            M.equal(table.concat(ids, ","), expected, target .. " matching products")
        end
        Verify(nil)
        filters[1].click(); Verify(1, "3")
        filters[2].click(); Verify(2, "2,3")
        filters[1].click(); Verify(1, "3")
        filters[2].click(); Verify(2, "2,3")
        filters[2].click(); Verify(nil)
        if init then
            filters[2].click(); Verify(2, "2,3")
            Professions.SetDefaultFilters(); Verify(nil)
        end
        filters[1].click(); Verify(1, "3")
        if init then
            M.equal(#box.provider.children[1].children, 1, "only definitely new appearance remains")
            M.equal(list.selected.recipeID, 3, "select filtered product")
            init(box, row, category.children[3])
        else
            M.equal(box.size, 1, "Mists filtered scroll size")
            M.equal(row:GetID(), 3, "Mists absolute skill index")
        end
        local state = craft.rows[row]
        M.equal(state.mark.icon.atlas, "common-icon-redx", "new product row")
        M.equal(hooks.badges[output].icon.atlas, "common-icon-redx", "new product output")
        M.check(not hooks.badges[row], "no small product overlay")
        M.equal(state.mark.points[1][4], -43, "independent mark before percent")
        M.check(row.Label:GetWidth() + row.Count:GetStringWidth() + 48 < 257 - 16, "label and count fit")
        M.equal(hooks.badges[output]:GetWidth(), 33, "55 percent of actual short side")
        output.Icon:SetSize(40, 40); output.scripts.OnSizeChanged(); M.RunTimers()
        M.equal(hooks.badges[output]:GetWidth(), 22, "resize reuses output badge")
        local tip = GameTooltip
        function tip:SetOwner(owner) self.owner = owner; self:ClearLines() end
        function tip:IsOwned(owner) return self.owner == owner end
        enter = enter or row.scripts.OnEnter
        enter(row); enter(row)
        M.equal(Count(tip, "幻化："), 1, "one row tooltip line")
        row.scripts.OnLeave(row)
        if init then init(box, row, category.children[4]) else craft:Bind(row, row.Label, row.Count, nil, "ring", 507) end
        M.check(not state.mark:IsShown(), "recycled non-appearance clears mark")
        pct:SetText("")
        local lock = M.NewRegion("Button")
        lock.GetLeft = function() return 275 end
        craft:Bind(row, row.Label, row.Count, lock, "owned", 501)
        M.equal(state.mark.points[1][4], -28, "no percentage: reserve lock")
        M.equal(state.icon, hooks.OWNED_ICON, "owned cross-armor row")
        hooks.PaintOutput(output, 501)
        hooks:RefreshIcons()
        M.equal(hooks.badges[output].icon.atlas, hooks.OWNED_ICON, "owned cross-armor output")
        M.check(hooks.badges[output].icon:IsShown() and not hooks.badges[output].text:IsShown(), "owned is not other source")
        hooks.PaintOutput(output, 503)
        M.check(hooks.badges[output].text:IsShown(), "other source output")
        hooks.PaintOutput(output, 9999)
        M.check(not hooks.badges[output]:IsShown(), "unknown clears output")
        craft:Bind(row, row.Label, row.Count, nil, "other", 503)
        M.equal(state.mark.text:GetText(), "|cffffd34e○|r", "other source row")
        M.check(state.mark.text:IsShown() and not state.mark.icon:IsShown(), "ring replaces check")
        craft.Enter(row); craft.Enter(row)
        M.equal(Count(tip, "来源 1/2"), 1, "crafting shares source progress once")
        M.equal(Count(tip, "物品 #503（当前）"), 1, "crafting marks current product")
        row.scripts.OnLeave(row)
        craft:Bind(row, row.Label, row.Count, nil, "unknown", 9999)
        M.check(not state.mark:IsShown(), "unknown clears old mark")
        if init then
            local empty = Node()
            box:SetDataProvider(empty); M.RunTimers()
            M.check(box.provider:IsEmpty() and list.NoResultsText:IsShown(), "search replaces active source")
            box:SetDataProvider(source); M.RunTimers()
            M.check(not box.provider:IsEmpty(), "search reset while filtered")
        end
        -- Keep the recipe and link stable; drive the actual account invalidation path.
        world.owned[4001] = true
        M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
        M.RunTimers()
        M.equal(craft:Icon(505), hooks.OWNED_ICON, target .. " plate learned on account")
        Verify(1, "")
        M.check(not hooks.badges[output]:IsShown(), target .. " empty filter clears output")
        if not init then
            M.check(not TradeSkillDetailScrollFrame:IsShown() and TradeSkillCreateButton.disabled
                and TradeSkillCreateAllButton.disabled, "empty native selection blocks crafting")
        end
        filters[2].click(); Verify(2, "2")
        M.check(state.mark:IsShown() and state.mark.text:IsShown(), "remaining row uses other-source mark")
        M.check(hooks.badges[output]:IsShown() and hooks.badges[output].text:IsShown(), "remaining selection matches row")
        if not init then M.check(TradeSkillDetailScrollFrame:IsShown(), "Mists restores detail on switch") end
        world.owned[2002] = true
        M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
        Verify(2, "")
        world.owned[2002] = nil
        M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
        Verify(2, "2")
        filters[1].click(); Verify(1, "")
        filters[1].click(); Verify(nil)
        filters[2].click(); Verify(2, "2")
        page.scripts.OnHide()
        M.check(not state.mark:IsShown() and not hooks.badges[output]:IsShown(), "hide clears both surfaces")
        page.scripts.OnShow(); Verify(nil)
        if target == "Mists" then
            -- Exercise late ALA attachment with the same real Hints/Index as native skills.
            local scroll = M.NewRegion("ScrollFrame", page)
            local frame = { HookedFrame = page, ScrollFrame = scroll, list = { 30566 },
                hash = { [30566] = 3 }, selected_sid = 30566 }
            page.Frame, page.selectedSkill = frame, 2
            row.Frame, row.Title, row.Num, row.Note = frame, row.Label, row.Count, pct
            row.prev_sid = 30566
            function row:GetDataIndex() return 1 end
            function scroll:HandleLineByRawIndex(i, fn) if i == 1 then return fn(row) end end
            function scroll:UpdateLines() end
            TradeSkillFrame_Update(); M.RunTimers()
            local detail = hooks.badges[output]
            M.equal(state.icon, hooks.OWNED_ICON, "ALA plate row reads account ownership")
            M.equal(detail.icon.atlas, hooks.OWNED_ICON, "ALA detail ignores stale native selection")
            world.owned[4001] = nil
            M.FireEvent("TRANSMOG_COLLECTION_UPDATED"); M.RunTimers()
            M.equal(addon.Hints:Describe(505).state, addon.Model.STATE.NOT_COLLECTABLE, "BoP wearer restriction preserved")
            for _, badge in ipairs({ state.mark, detail }) do
                M.check(badge:IsShown() and badge.icon:IsShown() and badge.icon.atlas == hooks.BADGE_ICON,
                    "ALA account missing despite wearer restriction")
            end
        end
    end
end
