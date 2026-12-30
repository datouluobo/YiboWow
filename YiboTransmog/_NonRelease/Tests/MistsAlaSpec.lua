-- Exercise the actual Mists adapter and shared layout, with a deferred row pool.
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")
M.InstallWoW(M.NewWorld())
local addon = { initialized = true, Target = {}, Collection = { EVENTS = { "TRANSMOG_COLLECTION_UPDATED" } }, Settings = {} }
function addon.Collection:After(_, fn) table.insert(M.timers, fn) end
function addon.Settings:BadgeCorner() return "TOPRIGHT" end
for _, path in ipairs({ "Common/ItemHooks", "Common/Crafting", "Mists/TradeSkill" }) do
    assert(loadfile("YiboTransmog/" .. path .. ".lua"))("YiboTransmog", addon)
end
local hooks, craft = addon.ItemHooks, addon.Crafting
addon.Hints = {}
function addon.Hints:IsActive() return true end
function addon.Hints:Invalidate() end
function addon.Hints:BadgeState(result, account) return account and result.accountState or result.state end
local S = { SOURCE_OWNED = "owned", SAME_APPEARANCE = "other", UNCOLLECTED = "missing" }
addon.Model = { STATE = S }
function addon.Hints:Describe(item)
    if item == "item:94582" then return { accountState = S.SOURCE_OWNED, restricted = true } end
    if item == "item:23839" then return { accountState = S.UNCOLLECTED, state = "notCollectable", restricted = true } end
    if item == "item:20" then return { accountState = S.SAME_APPEARANCE } end
    if item == 91 then return { accountState = S.UNCOLLECTED } end
end
function hooksecurefunc(obj, key, fn)
    if type(obj) == "string" then obj, key, fn = _G, obj, key end
    local before = obj[key]
    obj[key] = function(...) before(...); fn(...) end
end
TradeSkillFrame, TradeSkillSkillIcon = M.NewRegion("Frame"), M.NewRegion("Button")
TradeSkillSkillIcon.Icon = TradeSkillSkillIcon:CreateTexture()
TradeSkillSkillIcon.Icon:SetSize(40, 48)
TradeSkillFrame.selectedSkill = 2
TradeSkillListScrollFrame, TRADE_SKILLS_DISPLAYED = {}, 0
function FauxScrollFrame_GetOffset() return 0 end
function TradeSkillFrame_Update() end
function TradeSkillFrame_SetSelection() end
function GetTradeSkillInfo() return "armor", "easy", 12 end
function GetTradeSkillItemLink(i) return "item:" .. (i == 7 and 94582 or i == 8 and 23839 or i * 10) end
craft:Install()
M.RunTimers()
M.equal(hooks.badges[TradeSkillSkillIcon]:GetWidth(), 22, "native output before late attachment")

local frame = M.NewRegion("Frame", TradeSkillFrame)
TradeSkillFrame.Frame, frame.HookedFrame = frame, TradeSkillFrame
local scroll = M.NewRegion("ScrollFrame", frame)
frame.ScrollFrame = scroll
frame.T_HookedFrameWidgets = { ProductionIcon = TradeSkillSkillIcon }
frame.list, frame.hash = { 138883, 102, 103 }, { [138883] = 7, [102] = 4, [30566] = 8 }
frame.selected_sid = 138883
local detail = hooks.badges[frame.T_HookedFrameWidgets.ProductionIcon]
M.check(detail.text:IsShown(), "native selection starts on another source")
local row = M.NewRegion("Button", scroll)
row.Frame, row.Parent, row.id = frame, frame, 1
row:SetSize(300, 15)
row.Icon, row.Title, row.Num, row.Note = row:CreateTexture(), row:CreateFontString(), row:CreateFontString(), row:CreateFontString()
row.Icon:SetSize(11, 11)
function row.Icon:GetLeft() return 8 end
function row.Title:GetLeft() return 21 end
function row.Note:GetLeft() return 195 end
function row:GetRight() return 300 end
function row:GetRegions() return self.Icon, self.Title, self.Num, self.Note end
local offset = 0
function row:GetDataIndex() return offset + self.id end
function scroll:HandleLineByRawIndex(i, fn) if i == 1 then return fn(row) end end
function row.ScopedUpdate()
    row.prev_sid = frame.list[row:GetDataIndex()]
    row.Title:SetText("armor")
    row.Title:SetWidth(150)
    row.Num:SetText("[12]")
    row.Note:SetText("600 605 612 618")
end
function scroll:UpdateLines() addon.Collection:After(0, row.ScopedUpdate) end
row.ScopedUpdate()
TradeSkillFrame_Update()
local state = assert(craft.rows[row])
local mark = assert(state.mark)
M.equal(state.item, "item:94582", "filtered SID resolves absolute skill index")
local function VerifyProduct(icon)
    for _, badge in ipairs({ mark, detail }) do
        M.check(badge:IsShown() and badge.icon:IsShown() and not badge.text:IsShown(), "no stale ring")
        M.equal(badge.icon.atlas, icon, "row and production icon agree")
    end
    local anchor = mark.points[1]
    M.check(anchor[1] == "RIGHT" and anchor[2] == row and anchor[3] == "RIGHT", "independent row anchor")
    local markRight = row:GetRight() + anchor[4]
    M.equal(row.Note:GetLeft() - markRight, 10, "gap to first rank in UI units")
    M.check(row.Title:GetLeft() + row.Title:GetWidth() + 2 + row.Num:GetStringWidth() < markRight - mark:GetWidth(), "title and count clear mark")
end
VerifyProduct(hooks.OWNED_ICON)
M.check(not hooks.badges[row] and not hooks.badges[row.Icon], "no item corner on small icon")
M.equal(hooks.badges[TradeSkillSkillIcon]:GetWidth(), 22, "detail retains short-side ratio")
offset = 1
craft:Queue(true)
scroll:UpdateLines(); M.RunTimers()
M.check(not mark:IsShown() and state.item == "item:40", "scroll to non-appearance")
M.check(detail:IsShown() and detail.icon.atlas == hooks.OWNED_ICON, "scroll leaves selected output intact")
frame.selected_sid = 102
TradeSkillFrame_SetSelection(4); M.RunTimers()
M.check(not detail:IsShown(), "selection without appearance clears detail")
frame.list, offset, frame.selected_sid = { 30566 }, 0, 30566
function row.Note:GetLeft() return 210 end
scroll:UpdateLines(); M.RunTimers()
VerifyProduct(hooks.BADGE_ICON)
M.equal(TradeSkillFrame.selectedSkill, 2, "native selectedSkill stayed stale")
-- During a delayed rebind, never paint the new item against the old title.
frame.list, frame.hash[104], frame.selected_sid = { 104 }, 2, 104
TradeSkillFrame_Update()
M.check(not mark:IsShown() and not state.item, "pending title loses stale row binding")
M.check(detail:IsShown() and detail.text:IsShown(), "selected output independent of pending title")
scroll:UpdateLines(); M.RunTimers()
for _, badge in ipairs({ mark, detail }) do
    M.check(badge:IsShown() and badge.text:IsShown() and not badge.icon:IsShown(), "other source replaces cross")
    M.equal(badge.text:GetText(), hooks.OTHER_SOURCE_ICON, "other source symbol")
end
-- The same SID may map to a different native index after a profession refresh.
frame.hash[104] = 7
hooks:OnEvent("TRANSMOG_COLLECTION_UPDATED"); hooks:OnEvent("TRANSMOG_COLLECTION_UPDATED")
M.equal(#M.timers, 2, "one craft refresh and one icon refresh")
M.RunTimers()
VerifyProduct(hooks.OWNED_ICON)
frame.list, frame.selected_sid = { 30566 }, 30566
scroll:UpdateLines()
frame.list, frame.selected_sid = { 138883 }, 138883
scroll:UpdateLines(); M.RunTimers()
VerifyProduct(hooks.OWNED_ICON)
M.equal(state.item, "item:94582", "last deferred batch wins")
frame.selected_sid = 103
__ala_meta__ = { prof = { DT = { DataAgent = { get_cid_by_sid = function(sid) if sid == 103 then return 91 end end } } } }
frame.list, offset = { 103 }, 0
scroll:UpdateLines(); M.RunTimers()
M.check(state.item == 91 and state.mark == mark and mark:IsShown(), "search reuses row for unlearned recipe")
M.check(not detail:IsShown(), "unlearned recipe has no native production icon")
frame.list, frame.selected_sid = { 999 }, nil
scroll:UpdateLines(); M.RunTimers()
M.check(not mark:IsShown() and not state.item, "unknown product clears recycled row")
M.check(not detail:IsShown(), "empty selection cannot fall back to stale native index")
frame.list, frame.selected_sid = { 138883 }, 138883
scroll:UpdateLines(); M.RunTimers()
M.check(mark:IsShown(), "restored result")
row:Hide(); row.scripts.OnHide(row)
M.check(not mark:IsShown() and not state.item, "empty search hides pool row")
M.finish("MistsAlaSpec")
