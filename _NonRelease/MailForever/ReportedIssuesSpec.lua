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
        assert(core:RegisterAddon("MoneyFixture", { requiredAPI = 13 }))
        assert(core.Contracts:Register("MoneyFixture", { name = "character-archive.fields", kind = "provider", providerID = "MoneyFixture:money",
            version = { major = 1, minor = 0 }, methods = {
                GetFields = function() return { { id = "character.money", title = "Gold", width = 72, order = 110,
                    formatKind = "money", defaultVisible = true, defaultPreviewVisible = true } } end,
                Read = function(request)
                    local rows = {}
                    for _, id in ipairs(request.characterIDs) do rows[id] = { fields = { ["character.money"] = { value = 4214, state = "stale" } } } end
                    return { sourceID = "MoneyFixture:money", characters = rows }
                end,
            } }))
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
        local cell = assert(frame.rows[1].dynamicCells[index])
        assert(cell:GetWidth() >= core.UITheme:MeasureText(core.UITheme.Font.body, cell:GetText()) + 12,
            "archive money column must fit the complete formatted silver/copper and stale suffix")
        assert(frame.listHeader.dynamicCells[index]:GetWidth() == cell:GetWidth(), "money header and rows share one width")
    end
end
print("PASS: dual-target recipient picker, native name, realm scope, attachment transit and history; archive money width")
