local Addon, Core = _G.YiboCrafting, _G.YiboCore
local Legacy = {}
Addon.LegacyTradeSkill = Legacy

local function RecipeID(link)
    if type(link) ~= "string" then return nil end
    local family, id = link:match("|H([^:|]+):(%d+)")
    if family == "spell" or family == "enchant" or family == "trade" then return tonumber(id) end
end

local function OwnWindowShown()
    if not (TradeSkillFrame and TradeSkillFrame.IsShown and TradeSkillFrame:IsShown()) then return false end
    local function ReadFlag(name)
        local callback = _G[name]
        if type(callback) ~= "function" then return nil end
        local ok, value = pcall(callback)
        if not ok then return nil end
        return value == true
    end
    local linked, guild = ReadFlag("IsTradeSkillLinked"), ReadFlag("IsTradeSkillGuild")
    if linked == true or guild == true then return false end
    -- MoP Classic does not expose IsTradeSkillGuild.  A shown frame with an
    -- explicit false result from either source check is still an own-window
    -- candidate; unavailable optional checks must not suppress every scan.
    return linked == false or guild == false
end

local function CurrentProfession(characterID)
    if not (Core and Core.DataDomains) then return nil end
    local domain = Core.DataDomains:Get(characterID, "professions")
    if not domain or domain.state ~= "known" then return nil end
    local line = type(GetTradeSkillLine) == "function" and GetTradeSkillLine() or nil
    if type(line) ~= "string" or line == "" or line == "UNKNOWN" then return nil end
    local id
    for _, entry in ipairs(domain.data and domain.data.professions or {}) do
        if entry.name == line and type(entry.id) == "number" then
            if id and id ~= entry.id then return nil end
            id = entry.id
        end
    end
    return id
end

Legacy.RecipeID, Legacy.OwnWindowShown, Legacy.CurrentProfession = RecipeID, OwnWindowShown, CurrentProfession

local function RecipeAt(index)
    if type(index) ~= "number" or index < 1 or index % 1 ~= 0 then return end
    local name, kind = GetTradeSkillInfo(index)
    if type(name) ~= "string" or name == "" or not kind or kind == "" or kind == "header" or kind == "subheader" then return end
    local id = RecipeID(GetTradeSkillRecipeLink(index))
    local professionID = CurrentProfession(Core.Characters:GetCurrentID())
    if id and professionID then return { id = id, professionID = professionID } end
end

function Legacy:RecipeAt(index)
    if OwnWindowShown() then return RecipeAt(index) end
end

function Legacy:SelectedRecipe()
    if OwnWindowShown() then return RecipeAt(GetTradeSkillSelectionIndex()) end
end
