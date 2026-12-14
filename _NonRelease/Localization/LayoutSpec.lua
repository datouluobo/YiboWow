-- Real settings renderer and frame fixture from the existing workspace suite.
-- Geometry checks do not replace WoW font/rendering acceptance.
dofile("YiboMail/_NonRelease/Tests/WorkspaceSpec.lua")
local Core, checks = YiboCore, 0
-- EditBox focus is part of the native widget API used by settings inputs.
local fixtureMethods = getmetatable(UIParent).__index
fixtureMethods.HasFocus = fixtureMethods.HasFocus or function(self) return self.focused == true end
dofile("YiboCore/Util/LevelFilter.lua")
local function Check(value, label) checks = checks + 1; assert(value, label) end
-- Runtime/Target.lua (target-features:1) is loaded before account pages by every TOC;
-- this hand-built fixture must provide it too (CharacterArchive queries Core.Target:Has).
if not (Core.Target and Core.Target.Has) then dofile("YiboCore/Runtime/Target.lua") end
dofile("YiboCore/UI/AccountPages/CharacterArchive.lua")
dofile("YiboCore/UI/AccountPages/Overview.lua")
dofile("YiboCore/Runtime/SettingsRegistry.lua")
dofile("YiboCore/UI/Entry.lua")
dofile("YiboCore/_NonRelease/Tests/LoadSettingsPages.lua")
-- Any shown control's right edge stays inside the content pane.
local function RightEdge(control)
    local point = control.points and control.points[1]
    if not point then return 0 end
    local x = type(point[2]) == "number" and point[2] or (type(point[4]) == "number" and point[4] or 0)
    return x + control:GetWidth()
end
local fields = {
    { id = "identity", title = "Character", defaultVisible = true, defaultPreviewVisible = true },
    { id = "profession", title = "Primary profession", defaultVisible = true, defaultPreviewVisible = true },
}
Core.Fields = { GetByConsumer = function() return fields end }
Core.Locale:Initialize()
local view = Core.AccountView
view._pageOrder = {}
local business = { id = "fixture", addonName = "YiboFixture", title = "Fixture", fields = fields,
    previewEnabled = true, SetPreviewFieldVisible = function() end }
view._pageOrder[1], view._pages.fixture = business, business
view.settingsTargetPageID = "general"
local page = view._pages.settings
for _, language in ipairs({ "zh", "en" }) do
    Core.Locale.previewLanguage = language
    Core.Locale:RefreshBindings()
    for _, width in ipairs({ 620, 800, 1100 }) do
        local parent = CreateFrame("Frame", nil, UIParent); parent:SetSize(width, 650)
        page.Create(parent); view.settingsTargetPageID = "general"; parent.scroll:SetSize(width - 20, 550)
        page.Refresh(parent)
        Check(parent.settingsContentHeight > 0, "settings render")
        local languageRow
        for _, row in ipairs(parent.rows) do
            if row.controlType == "dropdown" and row.label:GetText() == Core:Text("LANGUAGE.TITLE") then languageRow = row end
        end
        Check(languageRow ~= nil, "language selector on the general page")
        Check(#languageRow.dropdown.options == 3, "three language modes")
        -- settings-workbench:2 has no in-page tab strip: 常规 renders only its own rows.
        for _, row in ipairs(parent.rows) do
            Check(not (row:IsShown() and (row.controlType == "entry-row" or row.controlType == "field-row")), "general is an independent page")
        end
        -- 页面与入口 and 字段与悬停: rows and their controls fit the pane.
        for _, target in ipairs({ "entries", "fields" }) do
            view.settingsTargetPageID = target; page.Refresh(parent)
            local rows = 0
            for _, row in ipairs(parent.rows) do
                if row:IsShown() and (row.controlType == "entry-row" or row.controlType == "field-row" or row.controlType == "list-row") then
                    rows = rows + 1
                    Check(RightEdge(row) <= parent.content:GetWidth() + 1, target .. " row stays within viewport")
                    for _, control in ipairs({ row.title, row.show, row.main, row.hover, row.channels and row.channels[1],
                        row.channels and row.channels[3] }) do
                        if control and control:IsShown() then
                            Check(RightEdge(control) <= row:GetWidth() + 1, target .. " control stays inside its row")
                            Check(control:GetHeight() <= row:GetHeight() + 0.01, target .. " control fits row height")
                        end
                    end
                end
            end
            Check(rows > 0, target .. " renders rows")
        end
        view.settingsTargetPageID="general";page.Refresh(parent)
        local previous = Core.Locale:GetLanguage()
        languageRow.dropdown.onValueChanged(previous == "en" and "zh" or "en")
        Check(Core.Locale:GetLanguage() == previous, "selection does not switch session text")
        page.Refresh(parent)
        local reload
        for _, row in ipairs(parent.rows) do
            if row.controlType == "button" and row.label:GetText() == Core:Text("LANGUAGE.RELOAD") then reload = row end
        end
        -- SetPreference may equal the session default in one iteration.
        if Core.Locale:IsReloadPending() then
            Check(reload ~= nil, "pending setting provides explicit reload action")
            local reloads = 0; ReloadUI = function() reloads = reloads + 1 end
            reload.scripts.OnClick(reload)
            Check(reloads == 1, "reload happens only on explicit click")
        end
    end
    Check(Core.UITheme:GetNavigationWidth() >= Core.UITheme:MeasureText(Core.UITheme.Font.body, Core:Text("CORE.CHARACTERS_SORTING")) + 40, "navigation includes natural label width")
    local dropdown = Core.UITheme:CreateDropdown(UIParent, 80, { { value = "long", label = "A longer English option" } })
    dropdown.scripts.OnClick(dropdown)
    Check(dropdown.menu:GetWidth() >= Core.UITheme:MeasureText(Core.UITheme.Font.body, "A longer English option") + 24, "popup fits natural option width")
end
Core.Locale.previewLanguage = nil
Core.Locale:RefreshBindings()
-- Core child navigation uses identical button and label anchors.
Core.AddonCatalog=Core.AddonCatalog or {}  -- target metadata is not loaded by this fixture
view.frame.preview=false;view.activePageID="settings";view.settingsTargetPageID="bar"
view:RefreshNavigation()
local offsets={}
for _,button in ipairs(view.frame.navButtons) do
 if button.shown then
  local id=button.settingsTargetID
  if button.pageID and button.pageID:match("^settings%-") and view:IsCoreSettingsTarget(id) and button.pageID~="settings-core-heading" then
   offsets[id]=button.points[1][2]
  end
 end
end
local aligned,count=true,0
for _,item in ipairs(view.CORE_SETTINGS_PAGES) do
 count=count+1
 if offsets[item.id]==nil or offsets[item.id]~=offsets.bar then aligned=false end
end
Check(count==7 and aligned,"all Core child pages align")
dofile("YiboCore/UI/AccountPages/Help.lua")
local about={id="about",internal=true,GetSurfaceMetrics=view._internal.GetAboutSurfaceMetrics}
view._pages.about=about
local sizes=view:GetSettings().pageSizes
sizes["about:default"]={width=960,height=800}
sizes["help:default"]={width=960,height=180}
view:ApplyPageSize(about,{viewMode="default"})
local aboutHeight=view.frame:GetHeight()
view:ApplyPageSize(view._pages.help,{viewMode="default"})
Check(view.frame:GetHeight()==aboutHeight,"help uses saved About height despite stale small Help size")
sizes["about:default"]=nil;sizes["help:default"]={width=960,height=180}
view:ApplyPageSize(view._pages.help,{viewMode="default"})
local helpHeight=view.frame:GetHeight()
view:ApplyPageSize(about,{viewMode="default"})
Check(view.frame:GetHeight()==helpHeight,"help and About share default height")
-- Dense role settings reuse the shared input and preserve validation.
local pagesBefore=view._pageOrder
local filters={}
view._pageOrder={}
for i=1,12 do
 local id="role-fixture-"..i
 filters[id]="90"
 local entry={id=id,addonName=id,title="Fixture "..i,fields={},characterFilter={}}
 entry.characterFilter.GetExpression=function() return filters[id] end
 entry.characterFilter.SetExpression=function(value) filters[id]=value;return true end
 view._pageOrder[i]=entry
end
for _,language in ipairs({"zh","en"}) do
 Core.Locale.previewLanguage=language;Core.Locale:RefreshBindings()
 for _,width in ipairs({620,1200}) do
  local host=CreateFrame("Frame",nil,UIParent);host:SetSize(width,650)
  -- settings-workbench:2: one 排序与过滤 table row per page (2 archive rows).
  page.Create(host);host.scroll:SetSize(width-20,550);view.settingsTargetPageID="sorting";page.Refresh(host)
  local inputs=0
  for _,row in ipairs(host.rows) do
   if row:IsShown() and row.controlType=="order-row" and row.input:IsShown() then
    inputs=inputs+1
    Check(row.input.placeholder~=nil,"role editor uses shared CreateInput")
    Check(row.input:GetWidth()<=120,"role editor stays compact")
    Check(RightEdge(row)<=host.content:GetWidth()+1,"order row fits the pane")
    if row.pageID=="role-fixture-1" then
     row.input:SetText(">=55");row.input.scripts.OnEnterPressed(row.input)
     Check(filters["role-fixture-1"]==">=55","shared input saves validated expression")
    end
   elseif row:IsShown() and row.controlType=="button" then
    Check(row:GetWidth()<host.content:GetWidth()*0.75,"role button does not span full pane")
   end
  end
  Check(inputs==14,"all business and archive filters retained")
 end
end
Core.Locale.previewLanguage=nil;Core.Locale:RefreshBindings();view._pageOrder=pagesBefore
view.activePageID="settings";view:RefreshNavigation()
local order={}
for _,button in ipairs(view.frame.navButtons) do
 if button.shown and button.settingsTargetID then order[#order+1]=button.settingsTargetID end
end
-- Heading (opens 常规), then the seven Core pages in their fixed order.
Check(order[1]=="general" and order[2]=="general" and order[3]=="window" and order[4]=="roster" and order[5]=="ordering"
 and order[6]=="entries" and order[7]=="fields" and order[8]=="bar","Core settings navigation order")
-- Real shared dropdown factories: peers exclude each other; nested group
-- selectors retain their parent and cannot survive the parent's closure.
local theme=Core.UITheme
local first=theme:CreateDropdown(UIParent,120,{{value=1,label="One"}})
local second=theme:CreateDropdown(UIParent,120,{{value=2,label="Two"}})
local multi=theme:CreateMultiSelectDropdown(UIParent,180,{
 {title="First",group="A"},{title="Second",group="B"},
})
first:Fire("OnClick");second:Fire("OnClick")
Check(not first.menu:IsShown() and second.menu:IsShown(),"ordinary dropdown peers are exclusive")
multi:Fire("OnClick")
Check(not second.menu:IsShown() and multi.menu:IsShown(),"multiselect excludes ordinary dropdown")
multi.groupSelector:Fire("OnClick")
Check(multi.menu:IsShown() and multi.groupSelector.menu:IsShown(),"nested group selector preserves parent")
first:Fire("OnClick")
Check(first.menu:IsShown() and not multi.menu:IsShown() and not multi.groupSelector.menu:IsShown(),"switching roots closes whole old menu chain")
first:Fire("OnClick");Check(not first.menu:IsShown(),"same button toggles closed")
multi:Fire("OnClick");multi.groupSelector:Fire("OnClick");multi:Hide()
Check(not multi.menu:IsShown() and not multi.groupSelector.menu:IsShown(),"hidden source closes its descendants")
first:Fire("OnClick");first.menu.buttons[1]:Fire("OnClick")
Check(first.value==1 and not first.menu:IsShown(),"selection still closes popup")
print("LocaleLayoutSpec passed: " .. checks .. " checks")
