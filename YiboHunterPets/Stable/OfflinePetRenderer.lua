local _, ns = ...
if not ns.YBP_TARGET_OK then return end

-- Renderer uses Core's scroll surface; both page and preview receive the same
-- already-filtered projection from OfflinePetPage.
function ns.CreateOfflinePetRenderer(core, text)
    local theme = core.UITheme
    local ALL = "__all__"
    local renderer, selectedID = {}, nil
    local selectedPet, familyFilter, searchQuery = nil, "", ""
    local pageID = "yibo-beastpaths-offline-pets"
    local function refresh() core.AccountView:NotifyPageChanged(pageID) end
    local function petName(pet)
        return type(pet.name) == "string" and pet.name ~= "" and pet.name or text("OFFLINE_UNNAMED")
    end
    local function petFamily(pet)
        return type(pet.family) == "string" and pet.family ~= "" and pet.family or text("OFFLINE_PET_FAMILY_UNKNOWN")
    end
    local function mapLine(pet)
        local hint = ns.PetSourceHint and ns.PetSourceHint(pet)
        local origin = pet.tameMapID or (hint and hint.map)
        if origin and C_Map and C_Map.GetMapInfo then
            local ok, info = pcall(C_Map.GetMapInfo, origin)
            if ok and info and info.name then
                return text(pet.tameMapID and "STABLE_TAME_MAP" or "STABLE_HINT_MAP", info.name)
            end
        end
        local creatureID = pet and pet.creatureID
        if type(creatureID) ~= "number" or creatureID <= 0 or creatureID % 1 ~= 0 then return text("STABLE_SOURCE_MAP") end
        local mapID
        for routeID, node in pairs(ns.routeNodeTooltips or {}) do
            local route = ns.pets and ns.pets[routeID]
            if type(node) == "table" and node.npcID == creatureID and route and type(route.mapID) == "number" then
                if mapID and mapID ~= route.mapID then return text("STABLE_SOURCE_MAP") end
                mapID = route.mapID
            end
        end
        if mapID and _G.C_Map and type(_G.C_Map.GetMapInfo) == "function" then
            local ok, info = pcall(_G.C_Map.GetMapInfo, mapID)
            if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
                return text("STABLE_SOURCE_MAP_CATALOG", info.name)
            end
        end
        return text("STABLE_SOURCE_MAP")
    end
    local function sourceMap(pet)
        return text("STABLE_DISPLAY_ID", tostring(pet.displayID or "—")) .. "\n" .. mapLine(pet)
    end
    local function configureModel(model)
        if type(model.SetModelScale) == "function" then pcall(model.SetModelScale, model, 1) end
        if type(model.SetCamera) == "function" then pcall(model.SetCamera, model, 0) end
        if type(model.SetPortraitZoom) == "function" then pcall(model.SetPortraitZoom, model, 0) end
        if type(model.SetCamDistanceScale) == "function" then pcall(model.SetCamDistanceScale, model, model.ybpCameraDistance or 1.5) end
        if type(model.RefreshCamera) == "function" then pcall(model.RefreshCamera, model) end
        if type(model.SetFacing) == "function" then pcall(model.SetFacing, model, 0.8) end
    end
    local function setModel(model, label, pet, icon)
        local id = pet and pet.displayID
        local valid = type(id) == "number" and id > 0 and id < math.huge and id % 1 == 0
        local ok = valid and model and model.ybpDisplayID == id
        if model and not ok then
            if model.ClearModel then model:ClearModel() end
            model.ybpDisplayID = nil
            ok = valid and type(model.SetDisplayInfo) == "function" and pcall(model.SetDisplayInfo, model, id)
            if ok then
                model.ybpDisplayID = id
                configureModel(model)
            end
        end
        if model then model:SetShown(ok == true) end
        label:SetShown(ok ~= true)
        local texture = pet and pet.icon
        if type(texture) == "number" then
            if texture <= 0 or texture >= math.huge or texture % 1 ~= 0 then texture = nil end
        elseif type(texture) ~= "string" or texture == "" or texture:find("|", 1, true)
            or texture:find(":", 1, true) or texture:find("[%c]") then texture = nil end
        if icon then
            if ok ~= true and texture then icon:SetTexture(texture); icon:Show() else icon:Hide() end
        end
    end
    local function makeModel(parent, distance)
        local ok, model = pcall(CreateFrame, "PlayerModel", nil, parent)
        if not ok then return nil end
        model:EnableMouse(false)
        model.ybpCameraDistance = distance or 1.5
        model:SetScript("OnModelLoaded", configureModel)
        return model
    end
    local function createCard(parent)
        local card = theme:CreateButton(parent, 120, "", "secondary")
        card.label:Hide()
        card.model = makeModel(card)
        if card.model then
            card.model:SetPoint("TOPLEFT", 5, -5)
            card.model:SetPoint("BOTTOMRIGHT", -5, 43)
        end
        card.unknown = theme:CreateText(card, theme.Font.assist, theme.Colors.muted, "CENTER")
        card.unknown:SetPoint("BOTTOMLEFT", 4, 44); card.unknown:SetPoint("BOTTOMRIGHT", -4, 44)
        card.unknown:SetText(text("STABLE_APPEARANCE_UNKNOWN"))
        card.icon = card:CreateTexture(nil, "ARTWORK")
        card.icon:SetSize(42, 42); card.icon:SetPoint("CENTER", card, "CENTER", 0, 17)
        card.name = theme:CreateText(card, theme.Font.body, theme.Colors.text, "CENTER")
        card.name:SetPoint("BOTTOMLEFT", 4, 24); card.name:SetPoint("BOTTOMRIGHT", -4, 24)
        card.info = theme:CreateText(card, theme.Font.assist, theme.Colors.muted, "CENTER")
        card.info:SetPoint("BOTTOMLEFT", 4, 7); card.info:SetPoint("BOTTOMRIGHT", -4, 7)
        card:SetScript("OnClick", function(self)
            if self.entry and not self.entry.pet.emptyLock then selectedPet = self.entry.key; refresh() end
        end)
        return card
    end
    local function createMain(parent)
        parent.search = theme:CreateInput(parent, { width = 190, placeholder = text("STABLE_SEARCH"),
            OnChanged = function(value, userInput)
                if userInput then searchQuery = value or ""; refresh() end
            end })
        parent.search:SetPoint("TOPLEFT", parent.characterSelect, "TOPRIGHT", theme.Space.xxs, 0)
        parent.familySelect = theme:CreateDropdown(parent, 145, {})
        parent.familySelect:SetPoint("TOPLEFT", parent.search, "TOPRIGHT", theme.Space.xxs, 0)
        parent.familySelect:SetMenuPageSize(8)
        parent.familySelect:SetOnValueChanged(function(value) familyFilter = value or ""; refresh() end)
        parent.detail = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        theme:ApplyPixelBackdrop(parent.detail, { background = true, pixels = 1 })
        parent.detail:SetBackdropColor(unpack(theme.Colors.panel)); parent.detail:SetBackdropBorderColor(unpack(theme.Colors.lineSoft))
        local inset = theme.Geometry.mainInset
        local top = inset + parent.characterSelect:GetHeight() + theme.Space.xs
        parent.detail:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -top)
        parent.detail:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -theme.Geometry.mainInset, theme.Geometry.mainInset)
        parent.detail:SetWidth(210)
        parent.detail.model = makeModel(parent.detail, 1.3)
        if parent.detail.model then parent.detail.model:SetPoint("TOPLEFT", 8, -8); parent.detail.model:SetPoint("TOPRIGHT", -8, -8); parent.detail.model:SetHeight(160) end
        parent.detail.unknown = theme:CreateText(parent.detail, theme.Font.body, theme.Colors.muted, "CENTER")
        parent.detail.unknown:SetPoint("TOPLEFT", 8, -130); parent.detail.unknown:SetPoint("TOPRIGHT", -8, -130)
        parent.detail.unknown:SetText(text("STABLE_APPEARANCE_UNKNOWN"))
        parent.detail.icon = parent.detail:CreateTexture(nil, "ARTWORK")
        parent.detail.icon:SetSize(64, 64); parent.detail.icon:SetPoint("TOP", parent.detail, "TOP", 0, -36)
        parent.detail.info = theme:CreateText(parent.detail, theme.Font.body, theme.Colors.text, "LEFT")
        parent.detail.info:SetPoint("TOPLEFT", 12, -180); parent.detail.info:SetPoint("TOPRIGHT", -12, -180)
        parent.detail.info:SetWordWrap(true); parent.detail.info:SetJustifyV("TOP")
        parent.cards, parent.headers = {}, {}
        parent.scroll:ClearAllPoints(); parent.scroll:SetPoint("TOPLEFT", parent.characterSelect, "BOTTOMLEFT", 0, -theme.Space.xs)
        parent.scroll:SetPoint("BOTTOMRIGHT", parent.detail, "BOTTOMLEFT", -theme.Space.sm, 0)
        parent.scroll:HookScript("OnVerticalScroll", function() if parent.renderVisible then parent.renderVisible() end end)
        parent.scroll:HookScript("OnSizeChanged", function(_, width)
            if not width or width < 1 or math.abs(width - (parent.lastStableWidth or 0)) < 1 then return end
            parent.lastStableWidth = width
            if parent.stableResizePending then return end
            parent.stableResizePending = true
            local function update()
                parent.stableResizePending = nil
                if parent:IsShown() then refresh() end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0, update) else update() end
        end)
    end
    local function sizeControls(parent, context)
        local controlsWidth = math.max(1, (context.surfaceAvailableWidth or parent:GetWidth()) - theme.Geometry.mainInset * 2 - theme.Space.xxs * 2)
        parent.characterSelect:SetWidth(math.min(220, math.floor(controlsWidth * 0.39)))
        parent.search:SetWidth(math.min(190, math.floor(controlsWidth * 0.33)))
        parent.familySelect:SetWidth(math.min(145, math.floor(controlsWidth * 0.28)))
    end
    local function renderMain(parent, context, row, invalidStore)
        local width = math.max(240, (parent.scroll:GetWidth() or 0) - 16)
        parent.content:SetWidth(width)
        local families, seen = { { value = "", label = text("STABLE_ALL_FAMILIES") } }, {}
        for _, group in ipairs({ row and row.active or {}, row and row.stable or {} }) do
            for _, pet in ipairs(group.items or {}) do
                local family = petFamily(pet)
                if not seen[family] then seen[family] = true; families[#families + 1] = { value = family, label = family } end
            end
        end
        table.sort(families, function(a, b)
            if a.value == b.value then return false end
            if a.value == "" then return true elseif b.value == "" then return false end
            return a.label < b.label
        end)
        if familyFilter ~= "" and not seen[familyFilter] then familyFilter = "" end
        parent.familySelect:SetOptions(families); parent.familySelect:SetValue(familyFilter)
        local columns = math.max(1, math.min(4, math.floor((width + 8) / 155)))
        local cardWidth = math.floor((width - (columns - 1) * 8) / columns)
        local cardHeight, headerHeight, y = 148, 30, 0
        local entries, headers = {}, {}
        local query = string.lower(searchQuery or "")
        local function groupItems(groupName, group)
            local label = text(groupName == "active" and "OFFLINE_ACTIVE" or "OFFLINE_STABLE")
            local captured = group and type(group.capturedAt) == "number" and date("%Y-%m-%d %H:%M", group.capturedAt) or "?"
            local heading = group and text("OFFLINE_GROUP", label, captured) or text("OFFLINE_UNKNOWN", label)
            local list, repeats, locks, occupied = {}, 0, 0, {}
            for _, pet in ipairs(group and group.items or {}) do
                list[#list + 1] = pet
                occupied[pet.slotID] = true
                if pet.locked then locks = locks + 1 end
                for _ = 1, math.min(205, tonumber(pet.nativeRepeats) or 0) do
                    repeats = repeats + 1
                    list[#list + 1] = pet
                end
            end
            if groupName == "active" and group and group.lockedSlots then
                for _, slot in ipairs(group.lockedSlots) do
                    if not occupied[slot] then
                        locks = locks + 1
                        list[#list + 1] = { slotID = slot, emptyLock = true, name = text("LOCKED_SLOT"),
                            icon = "Interface\\Icons\\INV_Misc_Key_03" }
                    end
                end
                table.sort(list, function(a, b) return a.slotID < b.slotID end)
            end
            if group and group.items then
                heading = heading .. " · " .. text("OFFLINE_PET_COUNT", tostring(#group.items))
                if locks > 0 then heading = heading .. " · " .. text("LOCK_COUNT", tostring(locks)) end
                if repeats > 0 then heading = heading .. " · " .. text("NATIVE_ROWS", tostring(#list), tostring(repeats)) end
            end
            headers[#headers + 1] = { y = y, value = heading }; y = y + headerHeight
            local count = 0
            y = y + theme.Space.xxs
            for i, pet in ipairs(list) do
                local repeated = pet == list[i - 1]
                local family, name = petFamily(pet), petName(pet)
                if (familyFilter == "" or family == familyFilter)
                    and (query == "" or string.find(string.lower(name .. " " .. family), query, 1, true)) then
                    local column, rowIndex = count % columns, math.floor(count / columns)
                    entries[#entries + 1] = { pet = pet, group = groupName, capturedAt = group.capturedAt,
                        repeated = repeated, key = groupName .. ":" .. tostring(pet.slotID) .. (repeated and ":repeat" .. i or ""), x = column * (cardWidth + 8), y = y + rowIndex * (cardHeight + 8) }
                    count = count + 1
                end
            end
            if count == 0 then
                local empty = group and group.items and #group.items == 0 and group.completeness == "complete"
                headers[#headers + 1] = { y = y, value = empty and text("OFFLINE_EMPTY")
                    or group and text("STABLE_NO_MATCH") or text("OFFLINE_UNKNOWN", label) }
                y = y + 28
            else y = y + math.ceil(count / columns) * (cardHeight + theme.Space.xs) - theme.Space.xs end
        end
        if row then
            local attempt = row.lastAttempt
            if type(attempt) == "table" and attempt.status == "unavailable" then
                local when = type(attempt.at) == "number" and date("%Y-%m-%d %H:%M", attempt.at) or "?"
                headers[#headers + 1] = { y = y, value = text("OFFLINE_ATTEMPT_UNAVAILABLE", when) }; y = y + 28
            end
            groupItems("active", row.active)
            y = y + theme.Space.md
            groupItems("stable", row.stable)
        else headers[1] = { y = 0, value = text(invalidStore and "OFFLINE_STORE_INVALID" or "OFFLINE_NO_DATA") }; y = 35 end
        local selected
        for _, entry in ipairs(entries) do if entry.key == selectedPet then selected = entry; break end end
        if not selected then
            for _, entry in ipairs(entries) do if not entry.pet.emptyLock then selected = entry; break end end
        end
        selectedPet = selected and selected.key or nil
        for index, header in ipairs(headers) do
            local label = parent.headers[index]
            if not label then label = theme:CreateText(parent.content, theme.Font.body, theme.Colors.text, "LEFT"); parent.headers[index] = label end
            label:ClearAllPoints(); label:SetPoint("TOPLEFT", 4, -header.y); label:SetWidth(width - 8); label:SetText(header.value); label:Show()
        end
        for index = #headers + 1, #parent.headers do parent.headers[index]:Hide() end
        parent.content:SetHeight(math.max(1, y)); parent.scroll:SetContentHeight(y)
        parent.renderVisible = function()
            local offset, viewport = parent.scroll:GetVerticalScroll() or 0, parent.scroll:GetHeight() or 0
            if viewport < 1 then viewport = 600 end
            local used = 0
            for _, entry in ipairs(entries) do
                if entry.y + cardHeight >= offset - cardHeight and entry.y <= offset + viewport + cardHeight then
                    used = used + 1
                    local card = parent.cards[used]
                    if not card then card = createCard(parent.content); parent.cards[used] = card end
                    card.entry = entry; card:ClearAllPoints(); card:SetPoint("TOPLEFT", entry.x, -entry.y); card:SetSize(cardWidth, cardHeight)
                    card:SetState(entry.key == selectedPet and "selected" or "default")
                    card.name:SetText(petName(entry.pet))
                    local level = type(entry.pet.level) == "number" and entry.pet.level > 0 and text("OFFLINE_PET_LEVEL", tostring(entry.pet.level)) or text("OFFLINE_PET_LEVEL_UNKNOWN")
                    if entry.repeated then level = text("NATIVE_REPEAT") elseif entry.pet.locked then level = text("LOCKED_SLOT") end
                    card.info:SetText(level .. " · " .. text("STABLE_SLOT", tostring(entry.pet.slotID)))
                    setModel(card.model, card.unknown, entry.pet, card.icon)
                    if entry.pet.emptyLock then
                        card.unknown:Hide()
                        card.info:SetText(text("STABLE_SLOT", tostring(entry.pet.slotID)))
                    end
                    card:Show()
                end
            end
            for index = used + 1, #parent.cards do parent.cards[index]:Hide() end
        end
        parent.renderVisible()
        setModel(parent.detail.model, parent.detail.unknown, selected and selected.pet, parent.detail.icon)
        if selected then
            local pet = selected.pet
            local level = type(pet.level) == "number" and pet.level > 0 and text("OFFLINE_PET_LEVEL", tostring(pet.level)) or text("OFFLINE_PET_LEVEL_UNKNOWN")
            local captured = type(selected.capturedAt) == "number" and date("%Y-%m-%d %H:%M", selected.capturedAt) or "?"
            parent.detail.info:SetText(text("STABLE_DETAIL_NAME", petName(pet)) .. "\n\n"
                .. text("STABLE_DETAIL_FAMILY", petFamily(pet)) .. "\n\n" .. level .. "\n\n"
                .. text("STABLE_DETAIL_LOCATION", text(selected.group == "active" and "OFFLINE_ACTIVE" or "OFFLINE_STABLE"), text("STABLE_SLOT", tostring(pet.slotID)))
                .. "\n\n" .. text("STABLE_DETAIL_CAPTURE", captured) .. "\n\n" .. sourceMap(pet))
        else parent.detail.unknown:Hide(); parent.detail.info:SetText("") end
    end
    -- "All hunters" account table (DEV-018): one row per pet across every
    -- eligible hunter, same search/family filters, duplicate appearance mark.
    local Account = ns.OfflinePetAccount
    renderer.ALL = ALL
    local accountColumns = { { key = "hunter", weight = 0.18 }, { key = "position", weight = 0.11 },
        { key = "name", weight = 0.2 }, { key = "family", weight = 0.13 }, { key = "level", weight = 0.08 },
        { key = "captured", weight = 0.18 }, { key = "duplicate", weight = 0.12 } }
    local accountHeaders = { hunter = "ACCOUNT_COL_HUNTER", position = "ACCOUNT_COL_POSITION", name = "ACCOUNT_COL_NAME",
        family = "ACCOUNT_COL_FAMILY", level = "ACCOUNT_COL_LEVEL", captured = "ACCOUNT_COL_CAPTURED",
        duplicate = "ACCOUNT_COL_DUPLICATE" }
    local function accountCell(entry, key)
        local pet = entry.pet
        if key == "hunter" then return entry.characterName or "?" end
        if key == "position" then return Account.Position(entry, text) end
        if key == "name" then return petName(pet) end
        if key == "family" then return petFamily(pet) end
        if key == "level" then
            return type(pet.level) == "number" and pet.level > 0 and tostring(pet.level) or "?"
        end
        if key == "captured" then
            local when = type(entry.capturedAt) == "number" and date("%Y-%m-%d %H:%M", entry.capturedAt) or "?"
            return entry.complete and when or text("ACCOUNT_CAPTURED_UNVERIFIED", when)
        end
        if key == "duplicate" then
            return Account.IsDuplicate(entry) and text("ACCOUNT_DUPLICATE", tostring(entry.sameAppearance)) or ""
        end
    end
    function renderer.AccountCell(entry, key) return accountCell(entry, key) end
    local function renderAccount(parent, context, rows)
        local width = math.max(240, (parent.scroll:GetWidth() or 0) - 16)
        parent.content:SetWidth(width)
        local all = Account.Build(rows)
        local families, seen = Account.Families(all, text)
        if familyFilter ~= "" and not seen[familyFilter] then familyFilter = "" end
        local options = { { value = "", label = text("STABLE_ALL_FAMILIES") } }
        for _, family in ipairs(families) do options[#options + 1] = { value = family, label = family } end
        parent.familySelect:SetOptions(options); parent.familySelect:SetValue(familyFilter)
        local entries = Account.Filter(all, searchQuery, familyFilter, text)
        local duplicates = 0
        for _, entry in ipairs(all) do if Account.IsDuplicate(entry) then duplicates = duplicates + 1 end end
        parent.accountEntries = entries
        local headers = { { y = 0, value = text("ACCOUNT_SUMMARY", tostring(#rows), tostring(#all), tostring(duplicates)) } }
        local rowHeight, top = 22, 28 + 22
        if #all == 0 then headers[2] = { y = 28, value = text("OFFLINE_NO_DATA") }
        elseif #entries == 0 then headers[2] = { y = 28 + 22, value = text("STABLE_NO_MATCH") } end
        for index, header in ipairs(headers) do
            local label = parent.headers[index]
            if not label then label = theme:CreateText(parent.content, theme.Font.body, theme.Colors.text, "LEFT"); parent.headers[index] = label end
            label:ClearAllPoints(); label:SetPoint("TOPLEFT", 4, -header.y); label:SetWidth(width - 8); label:SetText(header.value); label:Show()
        end
        for index = #headers + 1, #parent.headers do parent.headers[index]:Hide() end
        for _, card in ipairs(parent.cards) do card:Hide() end
        parent.accountHead = parent.accountHead or {}
        local x = 4
        for index, column in ipairs(accountColumns) do
            local label = parent.accountHead[index]
            if not label then label = theme:CreateText(parent.content, theme.Font.assist, theme.Colors.muted, "LEFT"); parent.accountHead[index] = label end
            local columnWidth = math.floor((width - 8) * column.weight)
            label:ClearAllPoints(); label:SetPoint("TOPLEFT", x, -28); label:SetWidth(columnWidth - 4)
            label:SetText(#all > 0 and text(accountHeaders[column.key]) or ""); label:Show()
            x = x + columnWidth
        end
        local height = top + #entries * rowHeight
        parent.content:SetHeight(math.max(1, height)); parent.scroll:SetContentHeight(height)
        local selected
        for _, entry in ipairs(entries) do if entry.key == selectedPet then selected = entry; break end end
        selected = selected or entries[1]; selectedPet = selected and selected.key or nil
        parent.accountRows = parent.accountRows or {}
        parent.renderVisible = function()
            local offset, viewport = parent.scroll:GetVerticalScroll() or 0, parent.scroll:GetHeight() or 0
            if viewport < 1 then viewport = 600 end
            local used = 0
            for index, entry in ipairs(entries) do
                local y = top + (index - 1) * rowHeight
                if y + rowHeight >= offset - rowHeight and y <= offset + viewport + rowHeight then
                    used = used + 1
                    local row = parent.accountRows[used]
                    if not row then
                        row = theme:CreateButton(parent.content, 100, "", "secondary")
                        row.label:Hide(); row.cells = {}
                        row:SetScript("OnClick", function(self)
                            if self.entry then selectedPet = self.entry.key; refresh() end
                        end)
                        parent.accountRows[used] = row
                    end
                    row.entry = entry
                    row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y); row:SetSize(width, rowHeight - 2)
                    row:SetState(entry.key == selectedPet and "selected" or "default")
                    local cx = 4
                    for c, column in ipairs(accountColumns) do
                        local cell = row.cells[c]
                        if not cell then cell = theme:CreateText(row, theme.Font.assist, theme.Colors.text, "LEFT"); row.cells[c] = cell end
                        local columnWidth = math.floor((width - 8) * column.weight)
                        cell:ClearAllPoints(); cell:SetPoint("LEFT", row, "LEFT", cx, 0); cell:SetWidth(columnWidth - 4)
                        cell:SetText(accountCell(entry, column.key))
                        if column.key == "hunter" then cell:SetTextColor(theme:GetCharacterNameColor(entry.class)) end
                        cell:Show()
                        cx = cx + columnWidth
                    end
                    row:Show()
                end
            end
            for index = used + 1, #parent.accountRows do parent.accountRows[index]:Hide() end
        end
        parent.renderVisible()
        setModel(parent.detail.model, parent.detail.unknown, selected and selected.pet, parent.detail.icon)
        if selected then
            local pet = selected.pet
            local level = type(pet.level) == "number" and pet.level > 0 and text("OFFLINE_PET_LEVEL", tostring(pet.level)) or text("OFFLINE_PET_LEVEL_UNKNOWN")
            local info = text("STABLE_DETAIL_NAME", petName(pet)) .. "\n\n" .. text("ACCOUNT_DETAIL_HUNTER", tostring(selected.characterName))
                .. "\n\n" .. text("STABLE_DETAIL_FAMILY", petFamily(pet)) .. "\n\n" .. level .. "\n\n"
                .. text("STABLE_DETAIL_LOCATION", Account.Position(selected, text), text("STABLE_SLOT", tostring(pet.slotID)))
                .. "\n\n" .. text("STABLE_DETAIL_CAPTURE", accountCell(selected, "captured"))
            if Account.IsDuplicate(selected) then info = info .. "\n\n" .. text("ACCOUNT_DUPLICATE_DETAIL", tostring(selected.sameAppearance)) end
            parent.detail.info:SetText(info .. "\n\n" .. sourceMap(pet))
        else parent.detail.unknown:Hide(); parent.detail.info:SetText("") end
    end
    local function hideAccount(parent)
        for _, row in ipairs(parent.accountRows or {}) do row:Hide() end
        for _, label in ipairs(parent.accountHead or {}) do label:Hide() end
        parent.accountEntries = nil
    end
    local function createSurface(parent, context)
        if not (context and context.preview) then
            parent.characterSelect = theme:CreateDropdown(parent, 220, {}, "character")
            parent.characterSelect:SetPoint("TOPLEFT", parent, "TOPLEFT", theme.Geometry.mainInset, -theme.Geometry.mainInset)
            parent.characterSelect:SetMenuPageSize(8)
            parent.characterSelect:SetOnValueChanged(function(id)
                selectedID = id
                selectedPet = nil
                core.AccountView:NotifyPageChanged("yibo-beastpaths-offline-pets")
            end)
        end
        parent.scroll = theme:CreateScrollFrame(parent)
        parent.scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", theme.Geometry.previewInset, -theme.Geometry.previewInset)
        parent.scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -theme.Geometry.previewInset, theme.Geometry.previewInset)
        parent.content = CreateFrame("Frame", nil, parent.scroll)
        parent.content:SetSize(500, 1)
        parent.scroll:SetScrollChild(parent.content)
        parent.scroll:BindScrollbarGutter(parent.content)
        parent.lines = {}
        if context and context.preview then
            parent.previewCells = {}
            parent.scroll:HookScript("OnVerticalScroll", function() if parent.renderVisible then parent.renderVisible() end end)
        else createMain(parent) end
    end
    local function refreshSurface(parent, context, rows, showPets, invalidStore)
        local selected
        if not context.preview and parent.characterSelect then
            sizeControls(parent, context)
            local options = {}
            if #rows > 0 then options[1] = { value = ALL, label = text("ACCOUNT_ALL_HUNTERS") } end
            for _, row in ipairs(rows) do
                options[#options + 1] = { value = row.id, label = row.name, class = row.class }
                if row.id == selectedID then selected = row end
            end
            local all = selectedID == ALL and #rows > 0
            selected = selected or (not all and rows[1]) or nil
            selectedID = all and ALL or (selected and selected.id or nil)
            parent.characterSelect:SetOptions(options)
            if #rows > 0 then
                parent.characterSelect:SetValue(selectedID)
                parent.characterSelect:Show()
            else
                parent.characterSelect:Hide()
            end
            if all and showPets ~= false and not invalidStore then
                parent.accountMode = true
                renderAccount(parent, context, rows)
                return
            end
            parent.accountMode = false
            hideAccount(parent)
        end
        if not context.preview then
            renderMain(parent, context, showPets ~= false and selected or nil, invalidStore)
            return
        end
        local width = core.AccountView:GetScrollSurfaceWidth(context, parent, 1000, 0)
        parent.content:SetWidth(width)
        local columns = math.max(1, math.min(5, math.floor((width - 8) / 100)))
        local cellWidth = math.floor((width - 8) / columns)
        local entries, headings, y = {}, {}, 0
        local function heading(value, class)
            headings[#headings + 1] = { text = value, class = class, y = y }
            y = y + 22
        end
        local function group(label, data)
            if not data then heading(text("OFFLINE_UNKNOWN", label)); return end
            local captured = type(data.capturedAt) == "number" and date("%Y-%m-%d %H:%M", data.capturedAt) or "?"
            heading(text("OFFLINE_GROUP", label, captured))
            if #data.items == 0 then
                heading(data.completeness == "complete" and text("OFFLINE_EMPTY") or text("OFFLINE_UNKNOWN", label))
                return
            end
            for index, pet in ipairs(data.items) do
                entries[#entries + 1] = { pet = pet, x = ((index - 1) % columns) * cellWidth,
                    y = y + math.floor((index - 1) / columns) * 92 }
            end
            y = y + math.ceil(#data.items / columns) * 92
        end
        if invalidStore then heading(text("OFFLINE_STORE_INVALID"))
        elseif #rows == 0 then heading(text("OFFLINE_NO_DATA")) end
        for _, row in ipairs(rows) do
            heading(row.name, row.class)
            if showPets ~= false then
                if row.lastAttempt and row.lastAttempt.status == "unavailable" then
                    local when = type(row.lastAttempt.at) == "number" and date("%Y-%m-%d %H:%M", row.lastAttempt.at) or "?"
                    heading(text("OFFLINE_ATTEMPT_UNAVAILABLE", when))
                end
                group(text("OFFLINE_ACTIVE"), row.active)
                group(text("OFFLINE_STABLE"), row.stable)
            end
        end
        for index, item in ipairs(headings) do
            local line = parent.lines[index]
            if not line then
                line = theme:CreateText(parent.content, theme.Font.body, theme.Colors.text, "LEFT")
                parent.lines[index] = line
            end
            line:ClearAllPoints(); line:SetPoint("TOPLEFT", 4, -item.y)
            line:SetWidth(width - 8); line:SetText(item.text)
            line:SetTextColor(theme:GetCharacterNameColor(item.class)); line:Show()
        end
        for index = #headings + 1, #parent.lines do parent.lines[index]:Hide() end
        parent.content:SetHeight(math.max(1, y)); parent.scroll:SetContentHeight(y)
        parent.renderVisible = function()
            local offset, viewport = parent.scroll:GetVerticalScroll() or 0, parent.scroll:GetHeight() or 0
            if viewport < 1 then viewport = 400 end
            local used = 0
            for _, entry in ipairs(entries) do
                if entry.y + 92 >= offset - 92 and entry.y <= offset + viewport + 92 then
                    used = used + 1
                    local cell = parent.previewCells[used]
                    if not cell then
                        cell = CreateFrame("Frame", nil, parent.content)
                        cell.model = makeModel(cell)
                        if cell.model then cell.model:SetPoint("TOPLEFT", 2, -2); cell.model:SetPoint("BOTTOMRIGHT", -2, 22) end
                        cell.unknown = theme:CreateText(cell, theme.Font.assist, theme.Colors.muted, "CENTER")
                        cell.unknown:SetPoint("CENTER", cell, "CENTER", 0, 10)
                        cell.unknown:SetText(text("STABLE_APPEARANCE_UNKNOWN"))
                        cell.icon = cell:CreateTexture(nil, "ARTWORK")
                        cell.icon:SetSize(36, 36); cell.icon:SetPoint("CENTER", cell, "CENTER", 0, 10)
                        cell.name = theme:CreateText(cell, theme.Font.assist, theme.Colors.text, "CENTER")
                        cell.name:SetPoint("BOTTOMLEFT", 2, 2); cell.name:SetPoint("BOTTOMRIGHT", -2, 2)
                        parent.previewCells[used] = cell
                    end
                    cell.entry = entry
                    cell:ClearAllPoints(); cell:SetPoint("TOPLEFT", entry.x + 4, -entry.y)
                    cell:SetSize(cellWidth, 90); cell.name:SetText(petName(entry.pet))
                    setModel(cell.model, cell.unknown, entry.pet, cell.icon); cell:Show()
                end
            end
            for index = used + 1, #parent.previewCells do parent.previewCells[index]:Hide() end
        end
        parent.renderVisible()

    end
    function renderer.Create(parent, context)
        parent.ybpSurfaces = {}
    end
    function renderer.Refresh(parent, context, rows, showPets, invalidStore)
        local mode = context.preview and "preview" or "main"
        local surface = parent.ybpSurfaces[mode]
        if not surface then
            surface = CreateFrame("Frame", nil, parent)
            surface:SetAllPoints(parent)
            createSurface(surface, context)
            parent.ybpSurfaces[mode] = surface
        end
        for key, other in pairs(parent.ybpSurfaces) do
            other:SetShown(key == mode)
        end
        refreshSurface(surface, context, rows, showPets, invalidStore)
    end
    function renderer.GetSurfaceMetrics(context)
        local count = #(context.characters or {})
        return { minContentWidth = context.preview and 320 or 440, naturalContentWidth = context.preview and 540 or 1100,
            minContentHeight = context.preview and 120 or 400, naturalContentHeight = context.preview and 420 or 720,
            scrollContentHeight = context.preview and 420 or count * 88, scrollFixedHeight = 30 }
    end
    return renderer
end
