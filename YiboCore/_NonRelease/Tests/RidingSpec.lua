-- Run from the workspace root against the real target manifests.
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local fieldID = "character.riding"

local function Start(target, readSpell, readSkill, saved, onSkillRead)
    local env, core, fire = Boot(target, saved, nil, function(e)
        if target == "Mists" then e.C_SpellBook = { IsSpellKnown = readSpell }
        else e.IsSpellKnown = readSpell end
        if target == "Mists" then
            e.C_TradeSkillUI = { GetTradeSkillDisplayName = function(id)
                assert(id == 762)
                if onSkillRead then onSkillRead() end
                return "Riding"
            end }
            e.GetNumSkillLines = function() return 2 end
            e.GetSkillLineInfo = function(index)
                if index == 1 then return "Riding", true end
                local rank = readSkill()
                if rank then return "Riding", false, nil, rank, 2 end
            end
        elseif readSkill then
            e.C_SkillInfo = { GetSkillLineInfoByID = readSkill }
        end
    end)
    fire("ADDON_LOADED"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD", true, false)
    return core, fire, env
end

local known = { [33388] = true, [34090] = true, [54197] = true, [130487] = true }
local mopRank, skillReads, spellReads = 198, 0, 0
local core, fire = Start("Mists", function(id)
    spellReads = spellReads + 1
    return known[id] == true
end, function() return mopRank end, nil, function()
    skillReads = skillReads + 1
end)
local field = assert(core.Fields._definitions[fieldID])
assert(not field.defaultVisible and not field.defaultPreviewVisible)
local character = core.Characters:GetCurrent()
local text, value = core.Fields:FormatValue(character, field)
assert(text == "200" and value.skillRank == 200, "shows the panel's numeric rank regardless of known riding spells")
assert(value.northrend and not value.oldWorld and not value.pandaria and value.cloudSerpent)
local lines = table.concat(field.GetTooltip(value), "\n")
assert(lines:find("寒冷天气飞行（诺森德）：已学", 1, true))
assert(lines:find("飞行大师执照（旧大陆）：未学", 1, true))
assert(lines:find("四风的智慧（潘达利亚）：未学", 1, true))
assert(lines:find("云端翔龙骑术：已学", 1, true))
fire("PLAYER_ENTERING_WORLD", false, false)
fire("SPELLS_CHANGED")
fire("LEARNED_SPELL_IN_TAB", 123)
assert(skillReads == 1 and spellReads == 4, "zoning and unrelated spell changes do not rescan")

known = { [90265] = true, [90267] = true, [115913] = true }
mopRank = 100
fire("SKILL_LINES_CHANGED")
fire("LEARNED_SPELL_IN_TAB", 90267)
local upgraded, current = core.Fields:FormatValue(core.Characters:GetCurrent(), field)
assert(upgraded == "200" and current.skillRank == 200, "a lower skill result cannot overwrite the saved rank")
assert(current.oldWorld and not current.pandaria and current.northrend and current.cloudSerpent)
assert(spellReads == 5, "learning a license checks only the matching spell")
mopRank = 373
fire("SKILL_LINES_CHANGED")
fire("SKILL_LINES_CHANGED")
assert(skillReads == 3, "max-rank Mists ignores further skill events")
fire("LEARNED_SPELL_IN_TAB", 115913)
local maxText, completed = core.Fields:FormatValue(core.Characters:GetCurrent(), field)
assert(maxText == "大师级" and completed.pandaria and spellReads == 6)
fire("LEARNED_SPELL_IN_TAB", 115913)
assert(spellReads == 6, "learned licenses are never rechecked")
local reloaded = Start("Mists", function() spellReads = spellReads + 1 end,
    function() return nil end, core.Database:GetDB(), function() skillReads = skillReads + 1 end)
assert(reloaded.Fields:FormatValue(reloaded.Characters:GetCurrent(), reloaded.Fields._definitions[fieldID]) == "大师级"
    and spellReads == 6 and skillReads == 3, "completed data skips native reads after reload")
assert(core.Fields:FormatValue(character, field) == text, "the snapshot used for an offline row remains independent of current spells")
local legacy = { domains = { riding = { data = { ground = 75, flight = 225, northrend = true } } } }
local legacyText, legacyValue = core.Fields:FormatValue(legacy, field)
assert(legacyText == "—" and legacyValue.northrend, "legacy inferred ranks are skipped while permit data remains visible")
assert(core.Fields:FormatValue({}, field) == "—", "characters without a snapshot show unknown")

local skillRank
local forever, update, env = Start("Forever", function() return false end, function(id)
    assert(id == 762)
    return skillRank and { rank = skillRank }
end)
field = assert(forever.Fields._definitions[fieldID])
assert(forever.Fields:FormatValue(forever.Characters:GetCurrent(), field) == "—")
skillRank = 78
update("SKILL_LINES_CHANGED")
assert(forever.Fields:FormatValue(forever.Characters:GetCurrent(), field) == "78", "native skill rank is used as-is")
env.IsSpellKnown = function(id) return id == 33391 end
update("SPELLS_CHANGED")
assert(forever.Fields:FormatValue(forever.Characters:GetCurrent(), field) == "78", "spell changes do not override the skill rank")
skillRank = 150
update("SKILL_LINES_CHANGED")
assert(forever.Fields:FormatValue(forever.Characters:GetCurrent(), field) == "150")
env.C_SkillInfo.GetSkillLineInfoByID = function() error("max rank must not rescan") end
update("SKILL_LINES_CHANGED")
assert(forever.Fields:FormatValue(forever.Characters:GetCurrent(), field) == "150")

local retail = Start("Retail", function() error("Retail must not read riding") end)
assert(not retail.Fields._definitions[fieldID] and not retail.DataDomains._definitions.riding)
assert(not retail.Fields._definitions["character.flight-permits"] and not forever.Fields._definitions["character.flight-permits"])
local wrongEnv, wrongCore, wrongEvent = Boot("Forever", nil, 1, function(e)
    e.IsSpellKnown = function() error("wrong target must not read riding") end
end)
wrongEvent("ADDON_LOADED"); wrongEvent("PLAYER_ENTERING_WORLD")
assert(not wrongCore:IsInitialized() and wrongEnv.YiboCoreForeverDB == nil)

local permitCore, _, e = Start("Mists", function(id) return id == 54197 end, function() return 225 end)
e.GetSpellTexture = function(id) return id + 100000 end
local permitsField = assert(permitCore.Fields._definitions["character.flight-permits"])
assert(not permitsField.defaultVisible and not permitsField.defaultPreviewVisible)
local saved = permitCore.Database:GetDB().characters.byID
local currentID = permitCore.Characters:GetCurrentID()
e.C_Spell = { GetSpellName = function(id) if id == 34090 then return "高级骑术" end end }
local screenshotCharacter = { id = currentID, level = 67, domains = { riding = { data = {
    skillRank = 225, northrend = false, oldWorld = true, pandaria = false, cloudSerpent = false,
} } } }
local rankText, snapshot = permitCore.Fields:FormatValue(screenshotCharacter, permitCore.Fields._definitions[fieldID])
assert(rankText == "高级" and permitCore.Fields._definitions[fieldID].GetTooltip(snapshot)[1] == "骑术：高级骑术（225）")
local screenshotPermits = permitCore.Fields:GetValue(screenshotCharacter, permitsField)
assert(screenshotPermits[1].status == "blocked" and screenshotPermits[2].status == "learned"
    and screenshotPermits[3].status == "blocked" and screenshotPermits[4].status == "blocked")
saved[currentID].level = 85
saved.Low = { id = "Low", name = "Low", level = 59, domains = { riding = { data = {
    skillRank = 150, northrend = false, oldWorld = false, pandaria = false, cloudSerpent = false,
} } } }
saved.Offline = { id = "Offline", name = "Offline", level = 90, domains = { riding = { data = {
    skillRank = 375, northrend = true, oldWorld = true, pandaria = true, cloudSerpent = true,
} } } }
saved.Unseen = { id = "Unseen", name = "Unseen", level = 90 }
permitCore.Characters:InvalidateAllCache()
local permits = permitCore.Fields:GetValue(permitCore.Characters:GetCurrent(), permitsField)
assert(permits[1].status == "learned" and permits[1].texture == 154197)
assert(permits[2].status == "available" and permits[2].texture == 190267)
assert(permits[3].status == "unknown" and permits[4].status == "unknown")
e.GetItemCount = function(id) return id == 245963 and 1 or 0 end
permits = permitCore.Fields:GetValue(permitCore.Characters:GetCurrent(), permitsField)
assert(permits[3].status == "available", "the current character can use a Four Winds tome at level 85")
assert(permitCore.Fields:GetValue(saved.Low, permitsField)[2].status == "blocked")
e.C_QuestLog = { GetLogIndexForQuestID = function(id) return id == 30188 and 2 end }
e.GetQuestLogTitle = function(index) assert(index == 2); return "Riding the Skies", nil, nil, nil, nil, 1 end
assert(permitCore.Fields:GetValue(permitCore.Characters:GetCurrent(), permitsField)[4].status == "available",
    "a live Cloud Serpent quest ready to turn in confirms eligibility")
e.C_QuestLog = nil

local view = permitCore.AccountView
local settings = view._internal.ArchiveSettings()
for _, archiveField in ipairs(permitCore.Fields:GetByConsumer("character-archive")) do
    local show = archiveField.id == "character.identity" or archiveField.id == permitsField.id
    settings.fields[archiveField.id], settings.previewFields[archiveField.id] = show, show
end
e.UIParent:Show()
local function CheckSlots()
    local rows = view.frame.instances.characters.rows
    local currentRow, lowRow, offlineRow, unseenRow
    for _, row in ipairs(rows) do
        if row:IsShown() then
            local name = row.dynamicCells[1]:GetText()
            if name == "Low" then lowRow = row
            elseif name == "Offline" then offlineRow = row
            elseif name == "Unseen" then unseenRow = row
            else currentRow = row end
        end
    end
    local slots = assert(currentRow).dynamicCells[2].flightPermits
    assert(slots[1].texture:IsShown() and slots[1].texture.texture == 154197)
    assert(slots[2].texture:IsShown() and slots[3].texture:IsShown())
    assert(slots[4].unknown:IsShown() and not slots[4].texture:IsShown())
    assert(not assert(lowRow).dynamicCells[2].flightPermits[1], "blocked positions are empty")
    local cached = assert(offlineRow).dynamicCells[2].flightPermits
    local unseen = assert(unseenRow).dynamicCells[2].flightPermits
    for index = 1, 4 do
        local target = cached[index]
        assert(target.texture:IsShown() and target.texture.points[1][2] == offlineRow,
            "offline permit artwork is positioned on the row during the first render")
        assert(target.points[1][4] == target.texture.points[1][4], "the tooltip matches the visible icon")
        assert(unseen[index].unknown:IsShown(), "unsampled offline characters show all four placeholders")
    end
    slots[2]:Fire("OnEnter")
    assert(e.GameTooltip.lines[1].text == "飞行大师执照（旧大陆）：可学但未学")
    slots[2]:Fire("OnLeave")
end
assert(view:ShowPreview("characters", e.Minimap))
CheckSlots()
view.frame:Hide()
view:Toggle("characters")
CheckSlots()
print("PASS riding archive: Mists, Forever, Retail")
