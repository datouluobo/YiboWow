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
assert(details:GetParent() ~= view and not view:IsShown() and not view.list.body:IsShown()
    and not view.scroll:IsShown(), "details replace both columns and filters in the main view")
page:RenderAccountPage(parent, context)
assert(details:IsShown() and Contains("Alt") and not view:IsShown(), "refresh keeps the base hidden behind details")
local back = details:GetChildren()
back:Fire("OnClick")
assert(not details:IsShown() and view:IsShown() and #view.list.visibleItems == 1 and view.selectedEntry.id == spellID)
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
local tabs = parent.recipeTabs
assert(tabs.activeID == "recipeComparison")
tabs.buttons.recipeMatrix:Fire("OnClick")
page:RenderAccountPage(parent, context)
assert(parent.recipeTabs == tabs and tabs.activeID == "recipeMatrix")
local matrix = parent.recipeMatrix.crafting
assert(matrix.sourceFilters.kind.value == "vendor" and matrix.sourceFilters.evidence.value == "review")
assert(#matrix.matrix.visibleItems == 51, "the matrix preserves the same reviewed vendor filter after switching views")
local matrixView = parent.recipeMatrix
matrix.matrix.rows[1].nameHit:Fire("OnClick", "LeftButton")
local matrixDetails = matrixView.recipeDetails
assert(matrixDetails:IsShown() and not matrixView:IsShown() and not matrix.matrix.header:IsShown())
matrixDetails.back:Fire("OnClick")
assert(not matrixDetails:IsShown() and matrixView:IsShown() and matrix.matrix.header:IsShown())

local characters = {}
for index = 1, 13 do
    characters[index] = {id = "Preview-" .. index, name = "Crafter " .. index, realm = "Realm " .. (index % 2)}
end
local preview = { preview = true, characters = characters, scope = "all", surfaceAvailableWidth = 760,
    surfaceAvailableHeight = 360, GetFieldVisible = context.GetFieldVisible }
local function PreviewAt(width)
    preview.surfaceAvailableWidth = width
    local metrics = page:GetMatrixSurfaceMetrics(preview)
    page:RenderAccountPage(parent, preview)
    local ui = parent.recipePreview.crafting
    local last, count = nil, 0
    for _, cell in ipairs(ui.matrix.header.cells) do
        if cell:IsShown() then last, count = cell, count + 1 end
    end
    local _, _, _, x = last:GetPoint(1)
    assert(x + last:GetWidth() <= ui.matrix.contentWidth + 0.0001, "the last header fits the same viewport as the rows")
    assert(metrics.scrollContentHeight == #ui.matrix.visibleItems * core.UITheme.Table.rowHeight)
    assert(not ui.sourceFilters:IsShown() and not parent.recipePreview.recipeDetails)
    return count, metrics
end
parent:SetSize(760, 360)
local count = PreviewAt(760)
assert(count < #characters, "constrained hover paginates instead of clipping character columns")
parent:SetSize(1800, 360)
local wideCount, wide = PreviewAt(1800)
assert(wideCount == #characters and wide.naturalContentHeight == wide.scrollFixedHeight + wide.scrollContentHeight,
    string.format("wide preview: %d columns, %g + %g used, %g preferred", wideCount,
        wide.scrollFixedHeight, wide.scrollContentHeight, wide.naturalContentHeight))
parent.recipePreview.crafting.search:InputText("item:" .. productID)
for _ = 1, 6 do flush() end
local _, filtered = PreviewAt(1800)
assert(filtered.scrollContentHeight == core.UITheme.Table.rowHeight and filtered.naturalContentHeight < wide.naturalContentHeight,
    "a short result does not reserve a full page of blank rows")

assert(core.Characters:SetShortName(current.id, "Short"))
assert(addon.Store:ApplyRecipeSpellSnapshot(alt.id, 129, {[3275] = true}, version, 1))
local function Option(dropdown, value)
    for _, option in ipairs(dropdown.options) do if option.value == value then return option end end
end
for _, isPreview in ipairs({false, true}) do
    local surface = isPreview and preview or context
    surface.characters = {current, alt}
    local ui = isPreview and parent.recipePreview.crafting or matrix
    ui.state.search = ""
    page.sourceKind, page.sourceEvidence = nil, nil
    ui.state.character, ui.state.professionFilter, ui.state.category = current.id, nil, nil
    page:RenderAccountPage(parent, surface)
    assert(#ui.profession.options == 2 and Option(ui.profession, 333) and not Option(ui.profession, 129))
    assert(Option(ui.character, current.id).label == "Short" and Option(ui.character, alt.id).label == "Alt")
    assert(not ui.matrix.header.cells[2]:IsShown() and #ui.matrix.visibleItems > 0)
    for _, row in ipairs(ui.matrix.visibleItems) do assert(row.entry.professionID == 333) end
    ui.state.character, ui.state.professionFilter = nil, 129
    page:RenderAccountPage(parent, surface)
    assert(not Option(ui.character, current.id) and Option(ui.character, alt.id), "profession filters roles in either surface")
end
tabs.buttons.recipeComparison:Fire("OnClick")
page:RenderAccountPage(parent, context)
assert(tabs.activeID == "recipeComparison" and parent.recipeTabs == tabs)
print("RecipeLookup OK: actual Mists manifests, recipe sources and evidence, product links, account filters and details")
