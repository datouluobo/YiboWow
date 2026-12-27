-- Detail-only pins display the last observed learning state, not live inventory.
local Addon, Core = _G.YiboCrafting, _G.YiboCore
local Pins = { providerID = "YiboCrafting:readings" }
Addon.RecipePins = Pins
local function L(key, ...) return Core.Locale:Get(Addon.NAME, key, ...) end

function Pins:Ref(entry, characterID)
    if not self.ref then return end
    return { providerID = self.providerID, itemType = "recipe", objectID = entry.professionID .. ":" .. entry.id,
        scope = characterID and { kind = "character", characterID = characterID } or { kind = "current" } }
end

local function Resolve(ref)
    if type(ref) ~= "table" or ref.providerID ~= Pins.providerID or ref.itemType ~= "recipe"
        or type(ref.scope) ~= "table" or type(ref.objectID) ~= "string" then return end
    local profession, recipe = ref.objectID:match("^(%d+):(%d+)$")
    profession, recipe = tonumber(profession), tonumber(recipe)
    local id = ref.scope.kind == "current" and Core.Characters:GetCurrentID()
        or ref.scope.kind == "character" and ref.scope.characterID
    if id and recipe and Addon.GoalTargets.Recipe(profession, recipe) then return id, profession, recipe end
end

local function Batch(request, describe)
    local rows = {}
    for index, ref in ipairs(request.refs or {}) do
        local id, profession, recipe = Resolve(ref)
        if describe then
            rows[index] = id and { title = Addon.GoalTargets.SpellName(recipe) or L("RECIPE_ID", recipe),
                providerTitle = L("PAGE_TITLE"), group = L("PAGE_TITLE") } or { gone = true }
        elseif not id then rows[index] = { status = "error", code = "unknown-ref" }
        else
            local state = Addon.Store:GetRecipeState(id, profession, recipe)
            local stamp
            if Addon.Store.GetProfession then
                local record = Addon.Store:GetProfession(id, profession)
                stamp = record and record.recipeSpellSnapshot and record.recipeSpellSnapshot.at
            else
                local character = Addon.Store.db.characters[id]
                local record = character and character.professions[profession]
                stamp = record and record.recipes[recipe] and record.recipes[recipe].observedAt
            end
            rows[index] = (state == "learned" or state == "unlearned") and {
                status = "ok", kind = "state", stateKey = state, observedAt = stamp,
                text = L(state == "learned" and "UI.LEARNED" or "UI.UNLEARNED"),
            } or { status = "unrecorded" }
        end
    end
    return describe and { items = rows } or { readings = rows }
end

function Pins:Initialize()
    if self.ref or not Core:HasCapability("floating-display", 1) then return end
    self.ref = Core.Contracts:Register(Addon.NAME, { name = "display.readings", kind = "provider",
        providerID = self.providerID, version = { major = 1, minor = 0 }, methods = {
            Search = function() return { rows = {} } end, -- pin from the recipe, no catalog-wide search
            Describe = function(request) return Batch(request, true) end,
            Read = function(request) return Batch(request, false) end,
        } })
end
