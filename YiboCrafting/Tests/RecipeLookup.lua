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
local function SelectStatus(status)
    for index, option in ipairs(view.status.options) do
        if option.value == status then return view.status.menu.buttons[index]:Fire("OnClick") end
    end
end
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
assert(#view.list.visibleItems == 1, "both applicable roles are confirmed unlearned")
context.characters[3] = {id = "Crafting-Test-Unobserved", name = "Unobserved", realm = current.realm}
page:RenderAccountPage(parent, context)
assert(#view.list.visibleItems == 0, "an unobserved role blocks a definite account negative")
SelectStatus("account-unknown")
assert(#view.list.visibleItems == 1)
print("RecipeLookup OK: actual Mists manifests, product links, account and character filters, persistent detail")
