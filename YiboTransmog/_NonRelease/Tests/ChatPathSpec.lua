-- YiboTransmog collection chat path spec (0.1.2): the native system line
-- "[item] has been added to your appearance collection." records one journal
-- entry (via = "chat") even when neither SOURCE_ADDED nor the ownership
-- reading changes (client 1.60.1.71346); SOURCE_ADDED and the chat line never
-- double-record; the revoke line revokes; a client without the format
-- globals falls back to the locale suffixes; every hit is kept in the capped,
-- validated `diag` list and shown by /ytm status; a 0.1.1 save loads.
-- Run from the repository root: lua YiboTransmog/_NonRelease/Tests/ChatPathSpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local ZH_LEARN = "%s已加入了你的外观收藏。"

local function World()
    local w = M.NewWorld()
    M.AddAppearance(w, 1, 100, { { id = 1001, itemID = 501, subclassID = 2, owned = true } }, { usable = true })
    M.AddAppearance(w, 1, 200, { { id = 2001, itemID = 502, subclassID = 4 }, { id = 2002, itemID = 503, subclassID = 4 } })
    M.AddAppearance(w, 1, 300, { { id = 3001, itemID = 504, subclassID = 4, sourceType = 2 } })
    M.AddAppearance(w, 1, 400, { { id = 4001, itemID = 12345, subclassID = 4, sourceType = 3 } })
    return w
end

local function Boot(world, options)
    options = options or {}
    local addon, core = M.Boot(world, options.core, { now = options.now or M.At(2026, 12, 10, 18), db = options.db,
        noChatGlobals = options.noChatGlobals, chatGlobals = options.chatGlobals })
    M.check(addon:Initialize(), "initialize")
    M.RunTimers()
    return addon, core
end

local function Learn(itemID, name) return M.ItemLink(itemID, name) .. " has been added to your appearance collection." end
local function Revoke(itemID) return M.ItemLink(itemID) .. " has been removed from your appearance collection." end

local function Status()
    M.printed = {}
    _G.SlashCmdList.YIBOTRANSMOG("status")
    return table.concat(M.printed, "\n")
end

-- (a) Chat line with a link, ownership NOT readable yet (the 71346 symptom):
-- one entry, method chat, diag stored and re-read 2 s later.
do
    local world = World()
    local addon = Boot(world)
    M.check(M.frames[1] and true, "frames exist")
    local registered = false
    for _, frame in ipairs(M.frames) do if frame.events.CHAT_MSG_SYSTEM then registered = true end end
    M.check(registered, "CHAT_MSG_SYSTEM registered")
    M.now = M.now + 120
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(12345, "Name"))
    M.equal(addon.Journal:GetCount(), 0, "chat handled one frame later")
    -- Unrelated system lines are ignored.
    M.FireEvent("CHAT_MSG_SYSTEM", "You are now Away: AFK")
    M.FireEvent("CHAT_MSG_SYSTEM", "Quest accepted: " .. M.ItemLink(501))
    M.RunTimers(1) -- the chat frame: ownership still unreadable as on 71346
    world.owned[4001] = true -- becomes readable by the 2 s re-check
    M.RunTimers()
    local list = addon.Journal:List()
    M.equal(#list, 1, "chat line records one entry")
    local entry = list[1]
    M.check(entry and entry.via == "chat", "entry via chat")
    M.check(entry and entry.sourceID == 4001 and entry.visualID == 400, "link resolved to source/visual")
    M.check(entry and entry.newAppearance == true, "new appearance")
    M.equal(entry and entry.itemID, 12345, "item id")
    M.equal(entry and entry.sourceType, 3, "source type from source info")
    M.equal(entry and entry.at, M.now, "stamped at the chat line")
    M.equal(addon.diagnostics.chatLines, 1, "only the collection line counted")
    M.equal(addon.diagnostics.recorded.chat, 1, "chat path counted")
    local diag = _G.YiboTransmogForeverDB.diag
    M.equal(diag and #diag, 1, "one diag record")
    local record = diag and diag[1]
    M.check(record and record.kind == "added" and record.itemID == 12345 and record.sourceID == 4001
        and record.visualID == 400 and record.categoryID == 1, "diag ids")
    M.check(record and record.inIndex == true and record.before == "none", "diag index before")
    M.check(record and record.hasNow == false and record.after == "none", "diag ownership unreadable at the line")
    M.check(record and record.result == "recorded" and record.reason == nil, "diag result")
    M.check(record and record.listed == true, "diag listed in sources")
    M.check(record and record.pattern == "global" and record.via == "link", "diag pattern / resolve path")
    M.equal(record and record.hasLater, true, "2 s re-check stored")
    M.check(addon.Store:ValidDiag(diag), "stored diag validates")
    local cells, _, note = addon.Pages.tabs.journal.EntryCells(entry)
    M.equal(cells[4], "商人", "chat entry uses its known source")
    M.equal(note, nil, "known source needs no chat note")
    local unknown = M.DeepCopy(entry); unknown.sourceType = nil
    cells, _, note = addon.Pages.tabs.journal.EntryCells(unknown)
    M.equal(cells[4], "来源未知", "unknown source remains explicit")
    M.equal(note, "收藏提示", "chat provenance is available on hover")
    -- Status shows the last diag without missing keys.
    local text = Status()
    M.check(text:find("12345", 1, true) ~= nil and text:find("4001", 1, true) ~= nil, "status shows diag ids")
    M.check(text:find("recorded", 1, true) ~= nil, "status shows diag result")
    M.check(not text:find("%[YiboTransmog:"), "status keys present (zh)")
    _G.YiboCore.language = "en"
    text = Status()
    M.check(text:find("Last collection line", 1, true) ~= nil, "English diag line")
    M.check(not text:find("%[YiboTransmog:"), "status keys present (en)")
    _G.YiboCore.language = "zh"
    -- Totals followed the incremental refresh (no full rebuild needed).
    M.equal(addon.Index:GetVisualState(400), "owned", "index refreshed (re-check frame)")
    -- The same line again (e.g. a second character) does not duplicate.
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(12345)); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "repeated line deduped by source")
    M.equal(_G.YiboTransmogForeverDB.diag[2].reason, "duplicate", "duplicate reason stored")
    -- A later snapshot diff does not record the visual again.
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED"); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "diff skips a chat-recorded visual")
end

-- (a2) Ownership readable at once: index totals update incrementally.
do
    local world = World()
    local addon = Boot(world)
    local before = addon.Stats:GetTotals().total
    world.owned[3001] = true
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(504))
    M.RunTimers(1)
    M.RunTimers()
    M.equal(addon.Stats:GetTotals().total, before + 1, "totals include the new appearance")
    local record = _G.YiboTransmogForeverDB.diag[1]
    M.check(record.hasNow == true and record.after == "owned", "diag now/after")
end

-- (b) Chat plus SOURCE_ADDED: one entry whichever order.
do
    local world = World()
    local addon = Boot(world)
    world.owned[2001] = true
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(502))
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 2001) -- same frame: the event wins
    M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "event + chat: one entry")
    M.equal(addon.Journal:List()[1].via, "event", "event path won")
    M.equal(addon.diagnostics.recorded.chat, 0, "chat skipped")
    M.equal(_G.YiboTransmogForeverDB.diag[1].reason, "duplicate", "chat skip reason")
    -- Chat first (frame passed), late SOURCE_ADDED for the same visual.
    world.owned[3001] = true
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(504)); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 2, "chat recorded the second appearance")
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 3001); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 2, "late event not recorded twice")
    -- Second source of a visual already recorded this session: skipped by visual.
    world.owned[2002] = true
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(503)); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 2, "same visual within the session deduped")
    local diag = _G.YiboTransmogForeverDB.diag
    M.equal(diag[#diag].reason, "visual-recorded", "visual dedupe reason")
end

-- (b2) A second source of an appearance owned before: entry is not a new appearance.
do
    local world = World()
    world.owned[2001] = true
    local addon = Boot(world)
    world.owned[2002] = true
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(503)); M.RunTimers()
    local entry = addon.Journal:List()[1]
    M.check(entry and entry.newAppearance == false, "other owned source: new source only")
end

-- (c) Revoke line revokes the entry.
do
    local world = World()
    local addon = Boot(world)
    world.owned[3001] = true
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(504)); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "recorded before revoke")
    world.owned[3001] = nil
    M.FireEvent("CHAT_MSG_SYSTEM", Revoke(504)); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 0, "revoke line removed the entry")
    local diag = _G.YiboTransmogForeverDB.diag
    M.check(diag[#diag].kind == "removed" and diag[#diag].result == "revoked", "revoke diag")
    M.equal(addon.Index:GetVisualState(300), "none", "index refreshed after revoke")
    -- Learning it again records again.
    world.owned[3001] = true
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(504)); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "re-learned after revoke")
end

-- (d) Missing globals: locale fallback (zh and en suffix) works; zhCN global works.
do
    local world = World()
    local addon = Boot(world, { noChatGlobals = true })
    M.FireEvent("CHAT_MSG_SYSTEM", M.ItemLink(504, "塑法魔杖") .. "已加入了你的外观收藏。"); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "zh fallback suffix")
    M.equal(_G.YiboTransmogForeverDB.diag[1].pattern, "fallback", "fallback pattern noted")
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(502)); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 2, "en fallback suffix")
    M.FireEvent("CHAT_MSG_SYSTEM", Revoke(502)); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "en fallback revoke")
    M.FireEvent("CHAT_MSG_SYSTEM", "[塑法魔杖]已加入了你的外观收藏。"); M.RunTimers()
    M.equal(addon.diagnostics.chatLines, 3, "line without a hyperlink ignored")

    local world2 = World()
    local addon2 = Boot(world2, { chatGlobals = { learn = ZH_LEARN } })
    M.FireEvent("CHAT_MSG_SYSTEM", M.ItemLink(12345, "塑法魔杖") .. "已加入了你的外观收藏。"); M.RunTimers()
    M.equal(addon2.Journal:GetCount(), 1, "zhCN client global")
    -- Pattern building escapes magic characters and positional %1$s.
    local C = addon2.Collection
    M.equal(C:FormatToPattern("%s (x)."), "^(.+) %(x%)%.$", "escaped pattern")
    M.equal(C:FormatToPattern("%1$s 100%% done"), "^(.+) 100%%%% done$", "positional capture")
    M.equal(C:FormatToPattern("no capture"), nil, "format without %s refused")
    M.equal(C:FormatToPattern(nil), nil, "missing global")
end

-- (e) Diag list capped, validated; old save without diag loads; bad diag refused.
do
    local world = World()
    local addon = Boot(world)
    for _ = 1, 35 do M.FireEvent("CHAT_MSG_SYSTEM", Learn(999)) end -- unknown item: no source
    M.RunTimers()
    local diag = _G.YiboTransmogForeverDB.diag
    M.equal(#diag, addon.Store.MAX_DIAG, "diag capped at 30")
    M.check(diag[1].result == "skipped" and diag[1].reason ~= nil, "unresolved line kept with reason")
    local Store = addon.Store
    M.check(Store:ValidDiag(nil), "absent diag valid")
    M.check(Store:ValidDiag({}), "empty diag valid")
    M.check(not Store:ValidDiag("x"), "non-table refused")
    local long = {}
    for index = 1, 31 do long[index] = { at = 1, kind = "added", result = "skipped" } end
    M.check(not Store:ValidDiag(long), "over-cap refused")
    M.check(not Store:ValidDiag({ { at = 1, kind = "other", result = "x" } }), "bad kind refused")
    M.check(not Store:ValidDiag({ { at = 1, kind = "added", result = "x", hasNow = "yes" } }), "bad flag refused")
    M.check(not Store:ValidDiag({ { at = 1, kind = "added", result = "x", extra = 1 } }), "unknown field refused")
    M.check(not Store:ValidDiag({ [2] = { at = 1, kind = "added", result = "x" } }), "sparse refused")
    M.check(Store:ValidEntry({ id = 1, sourceID = 1, at = 1, via = "chat" }), "via entry valid")
    M.check(not Store:ValidEntry({ id = 1, sourceID = 1, at = 1, via = "other" }), "unknown via refused")
    -- 0.1.1 save (no diag) loads and starts the list on the first hit.
    local old = M.DeepCopy(_G.YiboTransmogForeverDB)
    old.diag = nil
    local addon2 = Boot(World(), { db = old })
    M.check(addon2.Store:IsReady(), "0.1.1 save adopted")
    M.check(Status():find("尚未收到外观收藏聊天提示", 1, true) ~= nil, "status without diag")
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(504)); M.RunTimers()
    M.equal(#_G.YiboTransmogForeverDB.diag, 1, "diag started on an old save")
    -- Corrupt diag refused untouched.
    local bad = M.DeepCopy(_G.YiboTransmogForeverDB)
    bad.diag = { { at = "x" } }
    local addonBad = M.Boot(World(), nil, { db = bad })
    M.check(not addonBad:Initialize(), "corrupt diag refused")
    M.check(_G.YiboTransmogForeverDB == bad and bad.diag[1].at == "x", "corrupt diag left untouched")
end

-- (f) Link color forms, prefix-style format, revoke and unmatched capture.
do
    local function Core(itemID, name) return "|Hitem:" .. itemID .. "::::::::|h[" .. (name or "x") .. "]|h" end
    local ZH_SUFFIX = "已加入了你的外观收藏。"
    -- Parser alone (zhCN globals as on the live client).
    local world = World()
    local addon = Boot(world, { chatGlobals = { learn = ZH_LEARN, revoke = "%s已从你的外观收藏中移除。" } })
    local C = addon.Collection
    local forms = {
        { "|cnIQ2:", "|cnIQ2:" .. Core(504, "塑法魔杖") .. "|r" },
        { "|cnPURE_GREEN_COLOR:", "|cnPURE_GREEN_COLOR:" .. Core(504, "塑法魔杖") .. "|r" },
        { "|cff", "|cff1eff00" .. Core(504, "塑法魔杖") .. "|r" },
        { "no color", Core(504, "塑法魔杖") },
        { "odd name", "|cnIQ4:" .. Core(504, "a [b] (c) %d 100%") .. "|r" },
    }
    for _, form in ipairs(forms) do
        local kind, link = C:ParseCollectionChat(form[2] .. ZH_SUFFIX)
        M.equal(kind, "added", form[1] .. " link parsed")
        M.equal(link, form[2], form[1] .. " link returned with its wrapper")
    end
    local kind, link = C:ParseCollectionChat("|cnIQ2:" .. Core(504) .. "|r已从你的外观收藏中移除。")
    M.equal(kind, "removed", "zh revoke line parsed")
    M.check(link and link:find("|Hitem:504:", 1, true) ~= nil, "revoke link")
    M.equal(C:ParseCollectionChat("|cnIQ2:" .. Core(504) .. "|r已加入了你的背包。"), nil, "other suffix not matched")
    M.equal(C:ParseCollectionChat("你获得了物品：" .. M.ItemLink(504)), nil, "loot line not matched")
    -- End to end on the zhCN client: the |cnIQ2: line records.
    world.owned[3001] = true
    M.FireEvent("CHAT_MSG_SYSTEM", "|cnIQ2:" .. Core(504, "塑法魔杖") .. "|r" .. ZH_SUFFIX); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "|cnIQ2: line recorded")
    M.equal(_G.YiboTransmogForeverDB.diag[1].pattern, "global", "global rule noted")
    world.owned[3001] = nil
    M.FireEvent("CHAT_MSG_SYSTEM", Core(504, "塑法魔杖") .. "已从你的外观收藏中移除。"); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 0, "uncolored zh revoke line revoked")

    -- A global that differs from the real wording still matches through the
    -- locale suffixes (fallback rules are always tried after the global).
    local addonF = Boot(World(), { chatGlobals = { learn = "%s已加入外观收藏。" } })
    local kindF, _, sourceF = addonF.Collection:ParseCollectionChat("|cnIQ2:" .. Core(504) .. "|r" .. ZH_SUFFIX)
    M.check(kindF == "added" and sourceF == "fallback", "fallback suffix after a differing global")

    -- Prefix-style format: the link sits after the text.
    local worldP = World()
    local addonP = Boot(worldP, { chatGlobals = { learn = "你的外观收藏中加入了%s。", revoke = "你的外观收藏中移除了%1$s。" } })
    local CP = addonP.Collection
    kind, link = CP:ParseCollectionChat("你的外观收藏中加入了|cnIQ2:" .. Core(504) .. "|r。")
    M.equal(kind, "added", "prefix-style learn parsed")
    M.check(link == "|cnIQ2:" .. Core(504) .. "|r", "prefix-style link")
    M.equal(CP:ParseCollectionChat("你的外观收藏中移除了" .. M.ItemLink(504) .. "。"), "removed", "prefix-style revoke (%1$s)")
    M.equal(CP:ParseCollectionChat("别的前缀" .. M.ItemLink(504) .. "。"), nil, "wrong prefix not matched")
    worldP.owned[3001] = true
    M.FireEvent("CHAT_MSG_SYSTEM", "你的外观收藏中加入了" .. M.ItemLink(504) .. "。"); M.RunTimers()
    M.equal(addonP.Journal:GetCount(), 1, "prefix-style line recorded")
    M.equal(CP:SplitFormat("%s (x)."), "", "split: empty prefix")
    M.equal(select(2, CP:SplitFormat("%1$s done")), " done", "split: positional suffix")
    M.equal(CP:SplitFormat("%s and %s"), nil, "split: two captures refused")

    -- Unmatched capture: collection-like lines stored (first 10), escaped.
    local worldU = World()
    local addonU = Boot(worldU)
    local odd = "|cnIQ2:" .. Core(504, "塑法魔杖") .. "|r is now part of your appearances!"
    M.FireEvent("CHAT_MSG_SYSTEM", odd); M.RunTimers()
    local diag = _G.YiboTransmogForeverDB.diag
    M.equal(diag and #diag, 1, "unmatched line stored")
    local record = diag and diag[1]
    M.check(record and record.kind == "unmatched" and record.result == "unmatched", "unmatched kind")
    M.equal(record and record.text, (odd:gsub("|", "||")), "unmatched text escaped")
    M.equal(addonU.diagnostics.chatLines, 0, "unmatched line not counted as a collection line")
    M.check(addonU.Store:ValidDiag(diag), "unmatched record validates")
    -- Not collection-like: ignored.
    M.FireEvent("CHAT_MSG_SYSTEM", "Quest accepted: " .. M.ItemLink(501))
    M.FireEvent("CHAT_MSG_SYSTEM", "Your appearance collection is large.")
    M.equal(#_G.YiboTransmogForeverDB.diag, 1, "lines without link or keyword ignored")
    -- Long line: cut to 200 characters before escaping.
    local long = "外观" .. M.ItemLink(504) .. string.rep("x", 400)
    M.FireEvent("CHAT_MSG_SYSTEM", long)
    local stored = _G.YiboTransmogForeverDB.diag[2]
    M.equal(stored and #(stored.text:gsub("||", "|")), 200, "raw text cut to 200")
    -- Cap of 10 per session.
    for i = 1, 15 do M.FireEvent("CHAT_MSG_SYSTEM", "外观 " .. i .. " " .. M.ItemLink(504)) end
    local unmatched = 0
    for _, item in ipairs(_G.YiboTransmogForeverDB.diag) do if item.kind == "unmatched" then unmatched = unmatched + 1 end end
    M.equal(unmatched, addonU.UNMATCHED_LIMIT, "unmatched capped at 10 per session")
    M.equal(addonU.unmatchedChat, 17, "every unmatched line counted")
    -- A matched line still records and the status shows both.
    worldU.owned[3001] = true
    M.FireEvent("CHAT_MSG_SYSTEM", Learn(504)); M.RunTimers()
    M.equal(addonU.Journal:GetCount(), 1, "matched line after unmatched ones")
    local text = Status()
    M.check(text:find("3001", 1, true) ~= nil, "status shows the matched record")
    M.check(text:find("17", 1, true) ~= nil and not text:find("%[YiboTransmog:"), "status shows unmatched count")
    -- Validation of the text field.
    local Store = addonU.Store
    M.check(Store:ValidDiagRecord({ at = 1, kind = "unmatched", result = "unmatched", text = "a||b" }), "escaped text valid")
    M.check(not Store:ValidDiagRecord({ at = 1, kind = "unmatched", result = "unmatched", text = "a|b" }), "raw | refused")
    M.check(not Store:ValidDiagRecord({ at = 1, kind = "unmatched", result = "unmatched", text = string.rep("x", 401) }),
        "over-long text refused")
    M.check(not Store:ValidDiagRecord({ at = 1, kind = "unmatched", result = "unmatched", text = 5 }), "non-string text refused")
    -- Survives a reload (save round trip).
    local saved = M.DeepCopy(_G.YiboTransmogForeverDB)
    local addonR = Boot(World(), { db = saved })
    M.check(addonR.Store:IsReady(), "save with unmatched records loads")
    -- A new session starts a new cap.
    M.FireEvent("CHAT_MSG_SYSTEM", odd)
    M.equal(addonR.unmatchedChat, 1, "cap is per session")
end

M.finish("ChatPathSpec")
