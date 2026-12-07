local boot = dofile("_NonRelease/CoreForever/Harness.lua")
local env, core, fire, flush, load = boot(false, nil, nil, function(e)
    e.GetProfessions = function() return 1 end
    e.GetProfessionInfo = function() return "Enchanting", 1, 600, 600, nil, nil, 333 end
    e.IsLoggedIn = function() return true end
    local methods = getmetatable(e.CreateFrame("Frame")).__index
    methods.IsVisible = methods.IsShown
    methods.Enable = function(frame) frame:SetEnabled(true) end
    methods.Disable = function(frame) frame:SetEnabled(false) end
end)
fire("ADDON_LOADED")
for file in io.lines("YiboCrafting/YiboCrafting_Mists.toc") do
    file = file:gsub("\r", "")
    if file:match("%.lua$") then load("YiboCrafting/" .. file, "YiboCrafting") end
end
fire("ADDON_LOADED", "YiboCrafting")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
for _ = 1, 10 do flush() end
local addon = env.YiboCrafting
assert(addon.initialized)
local page = addon.AccountPage
local current = assert(core.Characters:GetCurrent())
local alt = {id = "Crafting-Test-Alt", name = "Alt", realm = current.realm}
local context = {characters = {current, alt}, scope = "all", surfaceAvailableWidth = 760,
    GetFieldVisible = function() return true end}
local spellID, productID = 1257682, 254314
local version = addon.RecipeCatalog.catalogVersion
assert(addon.Store:ApplyRecipeSpellSnapshot(current.id, 333, {[spellID] = false}, version, 1))
assert(addon.Store:ApplyRecipeSpellSnapshot(alt.id, 333, {[spellID] = true}, version, 1))
local parent = env.CreateFrame("Frame")
parent:SetSize(760, 470)
page:RenderAccountPage(parent, context)
local view = parent.recipeComparison
local link = "|cff1eff00|Hitem:" .. productID .. "::::::::80:::::|h[Unrelated client display name]|h|r"
view.search:InputText(link)
for _ = 1, 6 do flush() end
assert(#view.list.visibleItems == 1 and view.selectedEntry.id == spellID)
local function Select(dropdown, value)
    for index, option in ipairs(dropdown.options) do
        if option.value == value then return dropdown.menu.buttons[index]:Fire("OnClick") end
    end
end
local function SelectStatus(status) return Select(view.status, status) end
SelectStatus("account-learned")
assert(#view.list.visibleItems == 1, "one confirmed crafter is enough")
SelectStatus("account-unlearned")
assert(#view.list.visibleItems == 0, "a learned alt excludes the recipe")
SelectStatus("unlearned")
assert(#view.list.visibleItems == 1, "the existing character-level filter still works")
view.details:Fire("OnClick")
local details = view.recipeDetails
local function Contains(text)
    for _, line in ipairs(details.detailLines) do
        if type(line) == "string" and line:find(text, 1, true) then return true end
    end
end
assert(details:IsShown() and Contains("Alt") and Contains("74249") and Contains("254315"))
page:RenderAccountPage(parent, context)
assert(details:IsShown() and Contains("Alt"), "refresh keeps the selected recipe open")
local back = details:GetChildren()
back:Fire("OnClick")
assert(not details:IsShown() and #view.list.visibleItems == 1)
assert(addon.Store:ApplyRecipeSpellSnapshot(alt.id, 333, {[spellID] = false}, version, 1))
SelectStatus("account-unlearned")
local source = view.sourceFilters
Select(source.kind, "vendor")
Select(source.evidence, "verified")
assert(#view.list.visibleItems == 1, "verified vendor and account-unlearned filters intersect")
Select(source.evidence, "review")
assert(#view.list.visibleItems == 0, "a verified source does not match review")
Select(source.evidence, "verified")
context.characters[3] = {id = "Crafting-Test-Unobserved", name = "Unobserved", realm = current.realm}
page:RenderAccountPage(parent, context)
assert(#view.list.visibleItems == 0, "an unobserved role blocks a definite account negative")
SelectStatus("account-unknown")
assert(#view.list.visibleItems == 1)
SelectStatus(nil)
local function SearchProduct(id)
    view.search:SetValue("item:" .. id)
    view.search:Fire("OnEnterPressed")
end
Select(source.kind, "trainer")
SearchProduct(2581)
assert(#view.list.visibleItems == 1 and view.selectedEntry.id == 3276)
Select(source.kind, "quest")
SearchProduct(39520)
assert(#view.list.visibleItems == 1 and view.selectedEntry.id == 53056)
view.details:Fire("OnClick")
assert(Contains("13571") and Contains(core.Locale:Get("YiboCrafting", "UI.SOURCE_VERIFIED")))
back:Fire("OnClick")
Select(source.kind, "vendor")
Select(source.evidence, "review")
SearchProduct(75118)
assert(#view.list.visibleItems == 1 and view.selectedEntry.id == 1224178)
view.details:Fire("OnClick")
assert(Contains(core.Locale:Get("YiboCrafting", "UI.SOURCE_REVIEW")))
back:Fire("OnClick")
view.matrixButton:Fire("OnClick")
page:RenderAccountPage(parent, context)
local matrix = parent.recipeMatrix.crafting
assert(matrix.sourceFilters.kind.value == "vendor" and matrix.sourceFilters.evidence.value == "review")
assert(#matrix.matrix.visibleItems == 51, "the matrix preserves the same reviewed vendor filter after switching views")
print("RecipeLookup OK: actual Mists manifests, recipe sources and evidence, product links, account filters and details")
