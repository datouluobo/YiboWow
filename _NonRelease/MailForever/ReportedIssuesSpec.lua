local Boot = dofile("_NonRelease/MailForever/Harness.lua")
for _, forever in ipairs({ true, false }) do
    local e, core, mail, fire = Boot(nil, nil, forever)
    local current = core.Characters:GetCurrent()
    current.name, current.realm, current.faction = forever and "Alpha First" or "Alpha", forever and "" or "Realm", "Alliance"
    local alt = { id = "Player-Other", name = forever and "Beta Second" or "Beta", realm = "Realm", faction = "Alliance" }
    core.Characters.GetCurrent = function() return current end
    core.Characters.GetAllCached = function() return { current, alt } end
    local candidates = mail.Recipients:Candidates("characters")
    local address = forever and alt.name or alt.name .. "-Realm"
    assert(#candidates == 1 and candidates[1].address == address, "known account roles must survive native name validation")
    assert(mail.Recipients:SetShortcut(1, candidates[1].address))
    assert(mail.db.quickRecipients[1].address == address)
    assert(mail.Recipients:CanRuleSend(candidates[1].address), "complete account names retain Core faction evidence")
    assert(not mail.Recipients:Normalize("Bad\nName") and not mail.Recipients:Normalize("Bad|Name"))
    local page = core.AccountView._pages["mail-inbox"]
    local scope = { mode = "realm", realm = "Realm" }
    local query, reason = mail.Items:Query({ scope = scope })
    assert(forever and not page.scope and not query and reason == "scope-not-supported"
        or not forever and page.scope.mode == "realms" and query)
    local picker = mail.RecipientUI
    e.SendMailNameEditBox = e.CreateFrame("EditBox", nil, e.UIParent)
    picker:Open(e.Minimap)
    picker:Select({ source = "characters" })
    if forever then
        assert(not picker.popup.filter and #mail.Recipients:Query("characters", "Beta", "Old Realm") == 1)
    else
        assert(not mail.Recipients:Normalize("Beta Second"), "MoP still rejects spaces")
        assert(picker.popup.filter:IsShown() and #mail.Recipients:Query("characters", "Beta", "Old Realm") == 0)
    end
    picker:Select(picker:Entries()[1])
    assert(e.SendMailNameEditBox:GetText() == address and not picker.popup:IsShown(), "selected address reaches the native send box")
    local now = 1795006900
    e.GetServerTime = function() return now end
    mail.Compose.pendingSend = { characterID = current.id, recipient = address, subject = "Parcel", copper = 0,
        attachments = { { itemID = 7001, quantity = 2 } }, observedAt = now }
    fire("MAIL_SEND_SUCCESS")
    local transfers = assert(mail.Items:GetTransfers(alt.id)).records
    assert(#transfers == 1 and transfers[1].senderCharacterID == current.id and transfers[1].quantity == 2)
    local history = mail.HistoryModel:Query({ characters = { current, alt } }, { participant = alt.id, direction = "to" })
    assert(#history == 1 and history[1].record.recipient == address)
end
local BootCore = dofile("_NonRelease/CoreForever/Harness.lua")
for _, forever in ipairs({ true, false }) do
    for _, language in ipairs({ "zh", "en" }) do
        local e, core, fire, flush = BootCore(forever)
        e.TEST_GUID = "Player-MoneyTest"
        fire("ADDON_LOADED"); fire("PLAYER_LOGIN"); flush()
        core.Locale.language = language
        local money = { [e.TEST_GUID] = 4214, Copper = 9, Other = 0 }
        for _, id in ipairs({ "Copper", "Other" }) do
            core.Database:GetDB().characters.byID[id] = { id = id, name = id, realm = "", class = "MAGE", level = 6 }
        end
        core.Characters:InvalidateAllCache()
        assert(core:RegisterAddon("MoneyFixture", { requiredAPI = 13 }))
        assert(core.Contracts:Register("MoneyFixture", { name = "character-archive.fields", kind = "provider", providerID = "MoneyFixture:money",
            version = { major = 1, minor = 0 }, methods = {
                GetFields = function() return { { id = "character.money", title = "Gold", width = 72, order = 110,
                    formatKind = "money", defaultVisible = true, defaultPreviewVisible = true } } end,
                Read = function(request)
                    local rows = {}
                    for _, id in ipairs(request.characterIDs) do
                        rows[id] = { fields = { ["character.money"] = { value = money[id], state = "stale" } } }
                    end
                    return { sourceID = "MoneyFixture:money", characters = rows }
                end,
            } }))
        local archiveFields = core.Fields:GetByConsumer("character-archive")
        local expectedOrder = { "character.identity", "character.item-level", "character.level", "character.rested-xp",
            "character.resting", "character.zone", "character.money", "character.profession-primary", "character.profession-secondary" }
        for index, id in ipairs(expectedOrder) do
            assert(archiveFields[index].id == id, "archive field order: expected " .. id)
        end
        core.AccountView:ShowSettings("fields"); flush()
        local fieldRows = {}
        for _, row in ipairs(core.AccountView.frame.instances.settings.rows) do
            local fieldID = row:IsShown() and row.settingKey and row.settingKey:match("^fields:characters:(.+)$")
            if fieldID then fieldRows[#fieldRows + 1] = fieldID end
        end
        for index, id in ipairs(expectedOrder) do
            assert(fieldRows[index] == id, "settings field order: expected " .. id)
        end
        -- Measure the money column on the first column page: the archive has
        -- more fields than fit 800 px, so keep only identity and money visible.
        local shown = core.AccountView._internal.ArchiveSettings().fields
        for _, field in ipairs(core.Fields:GetByConsumer("character-archive")) do
            shown[field.id] = field.id == "character.identity" or field.id == "character.money"
        end
        core.AccountView:ShowPage("characters"); flush()
        local frame = core.AccountView.frame.instances.characters
        local fields = core.AccountView._internal.GetArchiveFields(false)
        local index
        for i, field in ipairs(fields) do if field.id == "character.money" then index = i end end
        local function VisibleMoneyCells(surface)
            local cells = {}
            for _, row in ipairs(surface.rows) do
                if row:IsShown() then cells[row.dynamicCells[1]:GetText()] = row.dynamicCells[index] end
            end
            return cells
        end
        local cells = VisibleMoneyCells(frame)
        local currentName = core.Characters:DisplayName(core.Characters:GetCurrent(), { realmMode = "full" })
        local cell = assert(cells[currentName])
        local theme = core.UITheme
        local parts = cell.moneyParts
        local moneyWidth = parts[2]:GetWidth() + parts[3]:GetWidth() + theme.Table.iconTextGap
            + theme.Geometry.compactColumnInset * 2 + theme.Geometry.compactColumnTolerance
        assert(cell:GetWidth() == moneyWidth and not parts[1], "only silver and copper contribute to the width")
        assert(frame.listHeader.dynamicCells[index]:GetWidth() == moneyWidth, "money header and rows share one width")
        local copper = cells.Copper.moneyParts[3]
        local zero = cells.Other.moneyParts[3]
        assert(copper.points[1][4] == parts[3].points[1][4] and zero.points[1][4] == parts[3].points[1][4],
            "copper aligns across mixed amounts, copper-only amounts, and zero")
        assert(copper:GetWidth() == parts[3]:GetWidth() and zero:GetText():match("^0|T"), "copper slots share a width and zero follows the rightmost coin")
        money.Other = 10000000
        core.AccountView:RefreshPage(); flush()
        cells = VisibleMoneyCells(frame)
        local gold = cells.Other.moneyParts[1]
        assert(gold:IsShown() and not cells.Other.moneyParts[3]:IsShown(), "a gold-only row uses the gold slot")
        assert(cells[currentName]:GetWidth() == moneyWidth + gold:GetWidth() + theme.Table.iconTextGap,
            "gold widens the column only while a visible row has gold")
        assert(cells[currentName].moneyParts[3].points[1][4] == copper.points[1][4],
            "adding gold keeps copper at the right edge")
        money.Other = 0
        core.AccountView.frame:Hide()
        assert(core.AccountView:ShowPreview("characters"))
        local preview = core.AccountView.frame.instances.characters
        assert(preview.listHeader.dynamicCells[index]:GetWidth() == moneyWidth
            and VisibleMoneyCells(preview)[currentName]:GetWidth() == moneyWidth, "hover preview reclaims the unused gold width")
    end
end
print("PASS: dual-target recipient picker, native name, realm scope, attachment transit and history; archive money width")
