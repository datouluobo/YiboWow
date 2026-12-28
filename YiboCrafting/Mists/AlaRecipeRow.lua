local Addon = _G.YiboCrafting

-- alaTradeSkill 505r.261224 reuses ScrollChild buttons. GetDataIndex
-- includes the scroll offset; prev_sid only changes after painting the row.
function Addon.ReadRecipeRow(row, visible)
    local window = TradeSkillFrame
    local frame = window and window.Frame
    if not visible(window) or not frame or frame.HookedFrame ~= window or row.Frame ~= frame
        or not visible(row) or not visible(frame.ScrollFrame) then return end
    local parent = row:GetParent()
    if not parent or parent:GetParent() ~= frame.ScrollFrame then return end
    local sid = frame.list[row:GetDataIndex()]
    if type(sid) ~= "number" or sid ~= row.prev_sid or not frame.hash then return end
    local entry = Addon.LegacyTradeSkill:RecipeAt(frame.hash[sid])
    if entry and entry.id == sid then return entry end
end
