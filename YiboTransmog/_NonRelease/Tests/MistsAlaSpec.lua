-- Exercise the actual Mists adapter and shared layout, with a deferred row pool.
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")
M.InstallWoW(M.NewWorld())
local addon = { initialized = true, Target = {}, Collection = {}, Settings = {} }
function addon.Collection:After(_, fn) table.insert(M.timers, fn) end
function addon.Settings:BadgeCorner() return "TOPRIGHT" end
for _, path in ipairs({ "Common/ItemHooks", "Common/Crafting", "Mists/TradeSkill" }) do
    assert(loadfile("YiboTransmog/" .. path .. ".lua"))("YiboTransmog", addon)
end
local hooks, craft = addon.ItemHooks, addon.Crafting
addon.Hints = {}
function addon.Hints:IsActive() return true end
function addon.Hints:Describe(item) if item ~= "item:40" then return {} end end
function addon.Hints:IsNewAppearance() return true end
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
function GetTradeSkillItemLink(i) return "item:" .. i * 10 end
craft:Install()
M.RunTimers()
M.equal(hooks.badges[TradeSkillSkillIcon]:GetWidth(), 22, "native output before late attachment")

local frame = M.NewRegion("Frame", TradeSkillFrame)
TradeSkillFrame.Frame, frame.HookedFrame = frame, TradeSkillFrame
local scroll = M.NewRegion("ScrollFrame", frame)
frame.ScrollFrame = scroll
frame.list, frame.hash = { 101, 102, 103 }, { [101] = 7, [102] = 4 }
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
M.equal(state.item, "item:70", "filtered SID resolves absolute skill index")
M.equal(mark.points[1][2], row, "independent row anchor")
M.equal(mark.points[1][4], -108, "three pixels before ranks")
M.check(row.Title:GetLeft() + row.Title:GetWidth() + 2 + row.Num:GetStringWidth() < 192 - mark:GetWidth(), "title and count clear mark")
M.check(not hooks.badges[row] and not hooks.badges[row.Icon], "no item corner on small icon")
M.equal(hooks.badges[TradeSkillSkillIcon]:GetWidth(), 22, "detail retains short-side ratio")
offset = 1
craft:Queue(true)
scroll:UpdateLines(); M.RunTimers()
M.check(not mark:IsShown() and state.item == "item:40", "scroll to non-appearance")
__ala_meta__ = { prof = { DT = { DataAgent = { get_cid_by_sid = function(sid) if sid == 103 then return 91 end end } } } }
frame.list, offset = { 103 }, 0
scroll:UpdateLines(); M.RunTimers()
M.check(state.item == 91 and state.mark == mark and mark:IsShown(), "search reuses row for unlearned recipe")
frame.list = { 999 }
scroll:UpdateLines(); M.RunTimers()
M.check(not mark:IsShown() and not state.item, "unknown product clears recycled row")
frame.list = { 101 }
scroll:UpdateLines(); M.RunTimers()
M.check(mark:IsShown(), "restored result")
row:Hide(); row.scripts.OnHide(row)
M.check(not mark:IsShown() and not state.item, "empty search hides pool row")
M.finish("MistsAlaSpec")
