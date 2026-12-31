local BootCore=dofile("_NonRelease/CoreForever/Harness.lua")
local checks=0
local function Check(value,label) checks=checks+1; assert(value,label) end
local function Boot(saved,configure,defaultManifest,language)
    local e,c,fire,_,load=BootCore(true,language and language.savedCore)
    local methods = getmetatable(e.CreateFrame("Frame")).__index
    methods.IsVisible = methods.IsShown
    if language then e.GetLocale=function() return language.client end end
    e.TEST_GUID="Player-Test-1"; e.GetServerTime=function() return 200000 end; e.IsLoggedIn=function() return true end
    e.C_Spell={GetSpellName=function(id) if id==12086 then return "暗纹面罩" end end}
    local d={shown=false,ready=true,reads=0,professionID=197,sourceCounter=1,rows={1001,1002},info={
        [1001]={recipeID=1001,name="Linen Tunic",learned=true},[1002]={recipeID=1002,name="Wool Tunic",learned=false}}}
    e.GetProfessions=function() if d.emptyProfile then return end; if d.profileFailure then error("not ready") end; return 1,nil,3,nil,nil,nil,7 end
    e.GetProfessionInfo=function(index)
        if d.profileBad then return "Unready",1,nil,nil,nil,nil,nil end
        local id=index==1 and 197 or (index==3 and 129 or 9123)
        return "Profession"..id,1,30,75,nil,nil,id
    end
    e.issecretvalue=function(value) return d.secret and value=="Linen Tunic" end
    e.ProfessionsFrame={IsShown=function() return d.shown end}
    e.C_TradeSkillUI={IsTradeSkillReady=function() return d.ready end,IsTradeSkillLinked=function() return d.linked==true end,
        IsTradeSkillGuild=function() return d.guild==true end,IsTradeSkillGuildMember=function() return d.member==true end,IsNPCCrafting=function() return d.npc==true end,
        GetBaseProfessionInfo=function() return {professionID=d.professionID,sourceCounter=d.sourceCounter} end,
        GetAllRecipeIDs=function() assert(d.shown,"closed profession API read"); d.reads=d.reads+1; if d.fail then error("read error") end; return d.rows end,
        GetRecipeInfo=function(id)
            local info=d.info[id]; if d.nilInfo then return end
            if info and d.changing then info=c.Defaults:Copy(info); info.learned=d.reads%2==0 end
            return info
        end,
        GetProfessionInfoByRecipeID=function(id) return {professionID=d.crossProfession and 171 or d.professionID} end}
    for _,action in ipairs({"CraftRecipe","CraftEnchant","SetRecipeItemNameFilter","SetOnlyShowLearnedRecipes","SetTradeSkillCategoryFilter","OpenTradeSkill","CloseTradeSkill"}) do
        e.C_TradeSkillUI[action]=function() error("unexpected profession action "..action) end
    end
    fire("ADDON_LOADED"); fire("PLAYER_LOGIN")
    e.YiboCraftingDB={sentinel="mists"}; e.YiboCraftingForeverDB=saved
    if configure then configure(e,c,d) end
    local manifestVersion
    for line in io.lines("YiboCrafting/"..(defaultManifest and "YiboCrafting.toc" or "YiboCrafting_Forever.toc")) do
        manifestVersion=manifestVersion or line:match("^## Version:%s*(%S+)")
        line=line:gsub("\r",""); if line:match("%.lua$") then load("YiboCrafting/"..line:gsub("\\","/"),"YiboCrafting") end
    end
    fire("ADDON_LOADED","YiboCrafting")
    local function Flush()
        for i=1,20 do if #e.TEST_TIMERS==0 then return end; local timers=e.TEST_TIMERS; e.TEST_TIMERS={}; for _,timer in ipairs(timers) do timer[2]() end end
        error("timer loop")
    end
    if defaultManifest then fire("PLAYER_LOGIN") end
    return e,c,e.YiboCrafting,fire,Flush,d,manifestVersion
end
if arg and arg[1]=="--memory" then
    return dofile("_NonRelease/CraftingForever/Memory.lua")(Boot)
end
local e,c,a,fire,flush,d,manifestVersion=Boot()
Check(a.initialized and a.VERSION==manifestVersion and c:IsInitialized() and c:CheckAPIVersion(14),"Crafting and compatible Core target manifests start")
Check(e.YiboCraftingDB.sentinel=="mists" and not e.YiboCraftingDB.characters,"Mists store untouched")
Check(a.RecipeCatalog[165][1294289] and not a.RecipeCatalog.catalogVersion
    and not a.RecipeStateScanner,"Forever loads its own catalog without the Mists scanner")
Check(a.GoalTargets.ref and a.GoalTargets.Recipe(165,1294289)==a.RecipeCatalog[165][1294289],
    "shared goal targets resolve the Forever catalog")
local function CheckProvider(name,id,minor)
    local count=0
    for _,provider in ipairs(c.Contracts:List(name,{major=1})) do
        if provider.owner=="YiboCrafting" then
            Check(provider.providerID==id and provider.version.minor==minor,name.." provider identity and version")
            count=count+1
        end
    end
    Check(count==1,name.." registered once by Crafting")
end
CheckProvider("action.targets","YiboCrafting:targets",2)
CheckProvider("display.readings","YiboCrafting:readings",0)
local hoofwarmers = a.RecipeCatalog[165][1294289]
Check(hoofwarmers.products[1]==274490 and hoofwarmers.teachingItems[1]==274491
    and hoofwarmers.materials[1][1]==4304 and hoofwarmers.materials[1][2]==12
    and hoofwarmers.materials[2][1]==8343 and hoofwarmers.materials[2][2]==2,"71139 product, materials and teaching relation")
Check(#hoofwarmers.vendors==2 and hoofwarmers.vendors[1][2]==253140 and hoofwarmers.vendors[1][6]==15
    and hoofwarmers.vendors[2][2]==253139 and hoofwarmers.vendors[2][6]==60,"Forever Wowhead vendor data joined on teaching item")
Check(a.RecipeCatalog[129][3275].grantSkill==1 and a.RecipeCatalog[129][3276].trainerHints[1]==2326,
    "game skill grant and DF trainer references remain separate")
local minorArcaneElixir = a.RecipeCatalog[171][1250791]
Check(#minorArcaneElixir.itemVendorsVerified==2
    and minorArcaneElixir.itemVendorsVerified[1][1]==250378 and minorArcaneElixir.itemVendorsVerified[1][2]==248196
    and minorArcaneElixir.itemVendorsVerified[2][1]==250378 and minorArcaneElixir.itemVendorsVerified[2][2]==256729
    and not minorArcaneElixir.itemVendorsHints,
    "independent vendor evidence and screenshot confirm both NPCs for the same teaching item")
local wornSmithHammer = a.RecipeCatalog[164][1317962]
Check(wornSmithHammer.itemVendorsVerified[1][1]==285289 and wornSmithHammer.itemVendorsVerified[1][2]==256730,
    "screenshot can add a vendor for an existing teaching item")
local campAnvil = a.RecipeCatalog[164][1263041]
Check(campAnvil.teachingItems[1]==273086 and not campAnvil.itemVendorsHints and not campAnvil.itemVendorsVerified,
    "PTR-only vendor is removed while the teaching item stays in the catalog")
local transmuteGold = a.RecipeCatalog[171][11479]
Check(not transmuteGold.trainerHints and not transmuteGold.trainerVerified
    and transmuteGold.itemVendorsVerified[1][1]==9304 and transmuteGold.itemVendorsVerified[1][2]==5594,
    "unrelated Mining trainer is removed while the observed Alchemy manual vendor remains")
fire("PLAYER_ENTERING_WORLD"); flush()
local profile=c.DataDomains:Get(e.TEST_GUID,"professions")
Check(profile.state=="known" and #profile.data.professions==3 and profile.data.professions[3].id==9123,"Core captures seventh slot and stable skill-line IDs")
Check(profile.data.professions[2].id==129 and profile.data.skillLineIDsAuthoritative,"secondary identity does not assume MoP slot semantics")
local fields=c.Fields:GetByConsumer("character-archive")
local byID={}; for _,field in ipairs(fields) do byID[field.id]=field end
Check(byID["character.first-aid"].Read(nil,profile.data).id==129,"Core archive fields use IDs rather than secondary positions")
Check(byID["character.archaeology"]==nil and c.Fields._definitions["character.archaeology"]==nil,"Forever has no archaeology field (target feature absent)")
Check(byID["character.profession-secondary"].Read(nil,profile.data)==nil,"missing second primary cannot borrow a secondary profession")
profile.data.professions[1].skillLevel=999
Check(c.DataDomains:Get(e.TEST_GUID,"professions").data.professions[1].skillLevel==30,"Core profile value copy")
e.SlashCmdList.YIBOCRAFTING(""); flush(); local panel=c.AccountView.frame.instances.crafting
local ui=panel.crafting
Check(ui.search:GetHeight()==30 and ui.character:GetHeight()==30 and ui.character.points[1][4]==12
    and ui.profession.points[1][4]==4 and ui.learning.points[1][4]==4,"main toolbar aligns search and filter group")
local matrix=ui.panel
local function Count() return #matrix.visibleItems end
local function Entry(index) return matrix.visibleItems[index].entry end
local function Cell(row,column) return matrix.rows[row].cells[column]:GetText() end
local function Select(dropdown, value)
    for index, option in ipairs(dropdown.options) do
        if option.value==value then dropdown.menu.buttons[index].scripts.OnClick(); flush(); return end
    end
    error("missing dropdown value: "..tostring(value))
end
local function RefreshSurface(preview, characters, width, fields)
    a.AccountPage:Refresh(panel,{preview=preview, surfaceAvailableWidth=width or 760, characters=characters,
        GetFieldVisible=fields})
end
local catalogCount = 0
for _, recipes in pairs(a.RecipeCatalog) do
    for _ in pairs(recipes) do catalogCount=catalogCount+1 end
end
Check(Count()==catalogCount and ui.heading:GetText():match("Profession197"),"unfiltered catalog shown before recipe observation")
ui.search:SetValue("半人马护蹄",true); flush()
Check(Count()==1 and Entry(1).id==1294289,"product catalog is searchable by name")
ui.search:SetValue("|cff1eff00|Hitem:274490::::::::80:::::|h[Different name]|h|r",true); flush()
Check(Count()==1 and Entry(1).id==1294289,"item links target product IDs rather than the display text")
matrix.rows[1]:Fire("OnClick")
local details = panel.recipeDetails
local function DetailContains(view, text)
    for _, line in ipairs(view.detailLines) do
        local value = type(line) == "table" and line.text or line
        if value:find(text,1,true) then return true end
    end
end
Check(details:IsShown() and DetailContains(details,"厚皮") and DetailContains(details,"凄凉之地")
    and DetailContains(details,a:T("UI.NO_CONFIRMED_MANUFACTURERS")),"click opens persistent material, source and manufacturer detail")
Check(not panel.recipeListSurface:IsShown() and not ui.toolbar:IsShown() and not matrix.header:IsShown(),
    "details replace the active main list and filters")
local back = details:GetChildren()
back:Fire("OnClick")
Check(not details:IsShown() and panel.recipeListSurface:IsShown() and Count()==1,"back returns to the same search results")
local source = ui.sourceFilters
Select(source.kind,"vendor")
Select(source.evidence,"verified")
Check(Count()==1,"the reputation vendor entry is verified")
Select(source.evidence,"review")
Check(Count()==0,"a verified vendor does not match a review filter")
ui.search:SetValue("item:4381",true); flush()
Check(Count()==1 and Entry(1).id==3952,"a separate reviewed vendor route is independently selectable")
Select(source.evidence,"verified")
Check(Count()==1 and Entry(1).id==3952,"a recipe may also have a verified route of the same type")
Select(source.kind,"quest")
Check(Count()==0,"evidence for a vendor does not qualify as verified quest evidence")
Select(source.kind,"trainer")
ui.search:SetValue("item:7189",true); flush()
Check(Count()==0,"a trainer hint cannot pass the verified filter")
Select(source.evidence,"review")
Check(Count()==1 and Entry(1).id==8895,"an unverified trainer is a review lead")
Select(source.evidence,"verified")
Select(source.kind,"quest")
ui.search:SetValue("暗纹面罩",true); flush()
Check(Count()==1 and Entry(1).id==12086 and Cell(1,1)==a:T("UI.UNKNOWN_SYMBOL"),
    "verified quest search retains the unobserved recipe as unknown")
Select(ui.learning,"account-unlearned")
Check(Count()==0,"a verified acquisition route alone cannot prove the account has not learned a recipe")
local savedQuestRecipe = {recipeID=12086, name="暗纹面罩", learned=false, observedAt=200000}
a.Store.db.characters[e.TEST_GUID] = {professions={[197]={observedAt=200000, recipes={[12086]=savedQuestRecipe}}}}
a:NotifyChanged(); flush()
Check(Count()==1 and Entry(1).id==12086,"verified quest and explicit account-unlearned filters intersect")
savedQuestRecipe.learned=true
a:NotifyChanged(); flush()
Check(Count()==0,"a learned recipe leaves the combined results")
a.Store.db.characters[e.TEST_GUID] = nil
Select(source.kind,nil)
Select(source.evidence,nil)
Select(ui.learning,"account-unknown")
Check(Count()==1,"a catalog recipe without a character observation is unconfirmed for the account")
Select(ui.learning,"all")
d.emptyProfile=true; fire("SKILL_LINES_CHANGED"); flush()
Check(Count()==1 and Cell(1,1)==a:T("UI.NOT_APPLICABLE_SYMBOL"),"unowned profession remains browsable")
Select(ui.learning,"unknown")
Check(Count()==0,"unowned professions are excluded from the unknown filter")
d.emptyProfile=nil; fire("SKILL_LINES_CHANGED"); flush()
Select(ui.learning,"all")
ui.search:SetValue("",true); flush()
ui.observedOnly.scripts.OnClick(ui.observedOnly); flush()
Check(ui.observedOnly:GetChecked() and Count()==0,"observed-only filter hides catalog-only rows")
Check(d.reads==0,"no recipes queried before own window")
d.shown=true; fire("TRADE_SKILL_SHOW"); flush()
local saved=a.Store:Get(e.TEST_GUID)
Check(saved.professions[197].recipes[1001].learned and not saved.professions[197].recipes[1002].learned,"explicit learned and unlearned facts committed")
local function Status(state, fresh)
    return a:T("UI."..state).."\n"..a:T(fresh and "FOREVER.OBSERVED" or "FOREVER.OLD")
end
Check(Count()==2 and matrix.rows[1].name:GetText()=="Linen Tunic","recipe names rendered")
Check(Cell(2,1)==Status("UNLEARNED",true),"unlearned UI text")
local filterReads=d.reads
ui.search:SetValue("  WOOL  ",true); flush()
Check(Count()==1 and Entry(1).id==1002 and ui.footer:GetText()==a:T("FOREVER.MATRIX_COUNTS",1,2),
    "search matches trimmed, case-insensitive recipe names")
matrix.rows[1]:Fire("OnClick")
Check(DetailContains(details,a:T("UI.OBSERVED_AT", e.date(a:T("FOREVER.OBSERVATION_DATE_FORMAT"),200000))),
    "an explicit unlearned observation displays its recorded time in the persistent detail")
back:Fire("OnClick")
Select(ui.learning,"learned")
Check(Count()==0,"learning and text filters intersect")
ui.search.clearButton.scripts.OnClick(); flush()
Check(ui.search:GetText()=="" and Count()==1 and Entry(1).id==1001,"clear restores results within selected learning state")
Select(ui.learning,"all")
ui.search:SetValue("1002",true); flush()
Check(Count()==1 and Entry(1).id==1002,"search matches recipe ID")
Select(ui.profession,129)
Check(Count()==0 and d.reads==filterReads,"profession filter does not rescan")
c.AccountView.frame:Hide(); Check(c.AccountView:ShowPreview("crafting",e.Minimap),"filtered page opens Core preview")
Check(Count()==2 and not ui.refresh:IsShown() and not source:IsShown(),"preview has independent filters and omits the source toolbar")
Check(Cell(1,1)==Status("LEARNED",true) and Cell(2,1)==Status("UNLEARNED",true),
    "preview uses the same explicitly learned and unlearned observations")
ui.search:SetValue("1001",true); flush()
Check(Count()==1 and Entry(1).id==1001,"preview search uses the shared filter")
ui.search:SetValue("",true); flush()
Select(ui.learning,"unknown")
Check(Count()==0,"explicit false does not pass the unknown filter")
Select(ui.learning,"unlearned")
Check(Count()==1 and Entry(1).id==1002,"the unlearned filter finds explicit false")
Select(ui.learning,"all")
local alt = {id="CraftingMatrixAlt",name="Alt",realm="Realm"}
a.Store.db.characters[alt.id] = {professions={[197]={observedAt=1,recipes={
    [1002]={recipeID=1002,name="Wool Tunic",learned=true,observedAt=1}
}}}}
local roster={c.Characters:GetCurrent(),alt}
ui.learning:SetValue("account-learned")
RefreshSurface(true,roster)
Check(Count()==2,"account learned includes a recipe learned by only one role")
ui.learning:SetValue("account-unlearned")
RefreshSurface(true,roster)
Check(Count()==0,"one unlearned role does not make that recipe account-wide unlearned")
ui.learning:SetValue("all")
local definition=c.AccountView._pages.crafting
Check(#definition.GetEligibleCharacters(roster,{preview=false})==2 and definition.scope.mode=="realms",
    "the main page admits offline snapshots and uses Core realm scope")
RefreshSurface(true,roster)
Check(Cell(1,2)==a:T("UI.UNKNOWN_SYMBOL") and Cell(2,2)==Status("LEARNED",false)
    and Cell(2,1)==Status("UNLEARNED",true),"same recipe shows independent character observations")
ui.character:SetValue(alt.id)
ui.learning:SetValue("unknown")
RefreshSurface(true,roster)
Check(Count()==1 and Entry(1).id==1001 and Cell(1,1)==a:T("UI.UNKNOWN_SYMBOL")
    and not matrix.header.cells[2]:IsShown(),"selected character can find missing observations across the visible roster")
ui.learning:SetValue("all")
RefreshSurface(true,roster,760,function(_, id) return id~="state" end)
Check(Cell(2,1)==a:T("UI.LEARNED"),"preview field projection can hide freshness")
ui.character:SetValue("all")
local altRecipes = a.Store.db.characters[alt.id].professions[197].recipes
for id=2001,2007 do altRecipes[id]={recipeID=id,name="Recipe "..id,learned=true,observedAt=1} end
RefreshSurface(true,roster)
Check(Count()==6 and ui.footer:GetText()==a:T("UI.PREVIEW_REMAINDER",6,9),"preview caps the shared matrix rows")
c.AccountView:HidePreview(); c.AccountView:Toggle("crafting"); flush()
Check(ui.profession.value==129 and ui.search:GetText()=="1002" and Count()==0,"returning to the full page restores session filters")
d.profileFailure=true; fire("SKILL_LINES_CHANGED"); flush()
d.profileFailure=nil; fire("SKILL_LINES_CHANGED"); flush()
ui.profession:SetValue("all")
ui.search.clearButton.scripts.OnClick(); flush()
RefreshSurface(false,roster)
Check(Count()==9 and Cell(1,2)==a:T("UI.UNKNOWN_SYMBOL"),"main window uses the full account matrix")
RefreshSurface(false,roster,350)
local pager=panel.yiboColumnPager
Check(pager.next:IsShown() and Cell(1,1)==Status("LEARNED",true), "narrow matrix starts with the current character")
local refreshPage=c.AccountView.RefreshPage
c.AccountView.RefreshPage=function() RefreshSurface(false,roster,350) end
pager.next.scripts.OnClick()
c.AccountView.RefreshPage=refreshPage
Check(Cell(1,1)==a:T("UI.UNKNOWN_SYMBOL") and not matrix.header.cells[2]:IsShown(),
    "pagination moves character headers and recipe cells together")
local longName = "天堂暴风乘风归测试角色"
roster[1].name = longName
for _, preview in ipairs({false, true}) do
    RefreshSurface(preview, roster)
    local header = matrix.header.cells[1]
    local cell = matrix.rows[1].cells[1]
    Check(header.label:GetText()==longName and header:GetWidth() - 2*c.UITheme.Table.cellInset >= header.label:GetStringWidth(),
        "full character name fits the matrix header on surface preview="..tostring(preview))
    Check(cell:GetWidth() == header:GetWidth(), "recipe cell and character header share the measured width")
end
local altSnapshot = a.Store.db.characters[alt.id]
a.Store.db.characters[alt.id] = nil
c.AccountView:HidePreview()
a:NotifyChanged(); flush()
saved.professions[197].recipes[1001].name="tampered"
Check(a.Store:Get(e.TEST_GUID).professions[197].recipes[1001].name=="Linen Tunic","Crafting snapshot detached")
Check(not a.Store:Get("Other"),"current GUID scope only")
local before=d.reads; for i=1,20 do fire("TRADE_SKILL_LIST_UPDATE") end; flush()
Check(d.reads-before==2,"recipe event burst coalesced")
Check(not a.Scanner:ReportText():find("GetRecipeInfo: arg="),"automatic scan skips per-row formatting")
do
    local read=e.C_TradeSkillUI.GetRecipeInfo
    local snapshot=a.Store.db.characters[e.TEST_GUID].professions[197]
    for _,failure in ipairs({"error","restricted","missing"}) do
        if failure=="error" then e.C_TradeSkillUI.GetRecipeInfo=function() error("not ready") end
        elseif failure=="restricted" then e.C_TradeSkillUI.GetRecipeInfo=read; d.secret=true
        else e.C_TradeSkillUI.GetRecipeInfo=nil end
        fire("TRADE_SKILL_LIST_UPDATE"); flush()
        Check(a.Scanner.state==(failure=="restricted" and "error" or "pending")
            and a.Store.db.characters[e.TEST_GUID].professions[197]==snapshot
            and not a.Scanner:ReportText():find("Linen Tunic"),"automatic read fails closed: "..failure)
        d.secret=nil
    end
    e.C_TradeSkillUI.GetRecipeInfo=read
end
d.info[1002].learned=true; fire("NEW_RECIPE_LEARNED"); flush()
Check(a.Store:Get(e.TEST_GUID).professions[197].recipes[1002].learned,"learning change committed")
d.rows={1001}; fire("TRADE_SKILL_LIST_UPDATE"); flush()
Check(a.Store:Get(e.TEST_GUID).professions[197].recipes[1002].learned and not a.Store:IsFresh(e.TEST_GUID,197,1002),"filter omissions retain historical learned fact")
for _,flag in ipairs({"linked","guild","member","npc"}) do d[flag]=true; before=d.reads; a.Scanner:Scan(); Check(d.reads==before and a.Scanner.state=="external","foreign profession rejected before recipes: "..flag); d[flag]=nil end
d.ready=false; before=d.reads; a.Scanner:Scan(); Check(d.reads==before and a.Scanner.state=="pending","unready source does not read or clear"); d.ready=true
for _,flag in ipairs({"fail","nilInfo","changing","crossProfession","secret"}) do
    d[flag]=true; a.Scanner:Scan(); Check(a.Store:Get(e.TEST_GUID).professions[197].recipes[1002].learned,"failed batch preserves prior facts: "..flag); d[flag]=nil
end
d.rows={}; a.Scanner:Scan(); Check(a.Scanner.state=="pending" and a.Store:Get(e.TEST_GUID).professions[197].recipes[1001],"empty list does not erase recipes")
d.rows={1001,1001}; a.Scanner:Scan(); Check(a.Scanner.state=="error","duplicate recipe IDs rejected")
d.rows={1001}; d.info[1001].learned=nil; a.Scanner:Scan(); Check(a.Scanner.state=="error","unknown learning state not treated as false"); d.info[1001].learned=true
d.professionID=171; before=d.reads; a.Scanner:Scan(); Check(d.reads==before and a.Scanner.state=="profile","unowned profession rejected"); d.professionID=197
a.Scanner:Scan(); c.AccountView.frame:Hide(); Check(c.AccountView:ShowPreview("crafting",e.Minimap),"Core owns preview")
Check(Count()==2 and not ui.refresh:IsShown(),"preview reuses saved recipes")
c.AccountView:HidePreview(); c.AccountView:Toggle("crafting")
d.shown=false; fire("TRADE_SKILL_CLOSE"); flush()
Check(not a.Store:IsFresh(e.TEST_GUID,197,1001) and Count()==2,"close retains stale snapshot")
Check(ui.refreshStatus==a:T("FOREVER.CLOSED") and Cell(1,1)==Status("LEARNED",false),
    "closed source retains learning state and switches freshness to the previous snapshot")
local disk=c.Defaults:Copy(e.YiboCraftingForeverDB)
local e2,c2,a2,f2,fl2,d2=Boot(disk)
f2("PLAYER_ENTERING_WORLD"); fl2(); e2.SlashCmdList.YIBOCRAFTING(""); fl2()
local restoredUI=c2.AccountView.frame.instances.crafting.crafting
restoredUI.observedOnly.scripts.OnClick(restoredUI.observedOnly); fl2()
Check(#c2.AccountView.frame.instances.crafting.crafting.panel.visibleItems==2 and not a2.Store:IsFresh(e2.TEST_GUID,197,1001),"saved recipes restored as historical snapshot")
d2.profileFailure=true; f2("SKILL_LINES_CHANGED"); fl2()
local staleProfile=c2.DataDomains:Get(e2.TEST_GUID,"professions")
Check(staleProfile.state~="known" and staleProfile.data.professions[1].id==197,"failed Core read preserves previous profile with non-known state")
d2.profileFailure=nil; f2("SKILL_LINES_CHANGED"); fl2()
d2.shown=true; f2("TRADE_SKILL_SHOW"); a2.Store:Delete({id=e2.TEST_GUID}); fl2()
Check(not a2.Store:Get(e2.TEST_GUID),"cleanup cancels queued recipe scan")
f2("TRADE_SKILL_LIST_UPDATE"); fl2(); a2.Store:Delete({id=e2.TEST_GUID},{replay=true,deletedAt=199999})
Check(a2.Store:Get(e2.TEST_GUID).professions[197].recipes[1001],"cleanup replay preserves newer observations")
d2.emptyProfile=true; f2("SKILL_LINES_CHANGED"); fl2()
Check(#c2.DataDomains:Get(e2.TEST_GUID,"professions").data.professions==0,"explicit skill event can confirm no professions")
e2.SlashCmdList.YIBOCRAFTING(""); fl2()
Check(not a2:OwnsProfession(197) and #c2.AccountView.frame.instances.crafting.crafting.panel.visibleItems==0,
    "removed profession cannot authorize a scan or enter the matrix")
local v1Env, _, v1Addon = Boot(nil,function(_,core)
    local original = core.HasCapability
    core.HasCapability = function(self, name, version)
        if name == "item-resolver" then return version <= 1 end
        return original(self, name, version)
    end
end)
Check(not v1Addon.initialized and v1Env.YiboCraftingForeverDB==nil,"item quality requires resolver version 2 before DB writes")
local noCheckboxEnv, _, noCheckboxAddon = Boot(nil,function(_,core) core.UITheme.CreateCheckbox=nil end)
Check(not noCheckboxAddon.initialized and noCheckboxEnv.YiboCraftingForeverDB==nil,"missing shared checkbox stops initialization before DB writes")
for _,cap in ipairs({"profession-profile","data-domains","localization","account-surface-budget","character-cleanup","basic-input","account-compact-layout","pixel-line","item-resolver"}) do
    local env,_,addon=Boot(nil,function(_,core) local old=core.HasCapability; core.HasCapability=function(self,name,version) return name~=cap and old(self,name,version) end end)
    Check(not addon.initialized and env.YiboCraftingForeverDB==nil,"required capability checked before DB: "..cap)
end
for _,mutate in ipairs({function(db) db.schema=2 end,function(db) db.clientScope.projectID=19 end,function(db) db.characters["Bad"]={professions={[197]={}}} end}) do
    local bad=c.Defaults:Copy(disk); mutate(bad); local _,_,addon=Boot(bad); Check(not addon.initialized,"incompatible saved schema/scope rejected")
end
local de,_,da=Boot(nil,nil,true)
Check(not (da and da.initialized) and not de.YiboCraftingDB.characters and not de.YiboCraftingForeverDB,
    "forced default manifest cannot write on Forever")
for _,case in ipairs({{"zhCN","auto","zh"},{"enUS","auto","en"},{"zhCN","en","en"},{"enUS","zh","zh"}}) do
    local coreSave=c.Defaults:Copy(c.Database:GetDB()); coreSave.settings.language=case[2]
    local env,core,addon,native,drain,data=Boot(nil,nil,nil,{client=case[1],savedCore=coreSave})
    native("PLAYER_ENTERING_WORLD"); data.shown=true; native("TRADE_SKILL_SHOW"); drain(); env.SlashCmdList.YIBOCRAFTING(""); drain()
    local page=core.AccountView.frame.instances.crafting.crafting
    page.observedOnly.scripts.OnClick(page.observedOnly); drain()
    local cell=page.panel.rows[2].cells[1]
    Check(core.Locale:GetLanguage()==case[3] and cell:GetText():find(addon:T("UI.UNLEARNED"),1,true)
        and page.search.placeholder:GetText()==addon:T("FOREVER.SEARCH"),"four session language modes")
    Check(cell:GetWidth() >= core.UITheme:MeasureText(core.UITheme.Font.assist,addon:T("FOREVER.OBSERVED")),
        "compact recipe column fits translated status: "..case[3])
    Check(#core.Locale:GetMissingEnglish("YiboCrafting")==0,"Crafting target resources complete")
end
Check(#e.TEST_MESSAGES==0,"no hidden callbacks: "..table.concat(e.TEST_MESSAGES," | "))
local ve,vc,va,vf,vd,vdata=Boot()
vf("PLAYER_ENTERING_WORLD"); vdata.shown=true; vf("TRADE_SKILL_SHOW"); vd(); ve.SlashCmdList.YIBOCRAFTING(""); vd()
local vp=vc.AccountView.frame.instances.crafting
local vm=vp.crafting.panel
vp.crafting.observedOnly.scripts.OnClick(vp.crafting.observedOnly); vd()
local many={}; for id=10000,13000 do many[id]={recipeID=id,name="Recipe"..id,learned=true,observedAt=200000} end
Check(va.Store:Commit(ve.TEST_GUID,197,many,200000),"large observed set commits")
vd(); Check(#vm.visibleItems==3003 and #vm.rows<100,"large recipe lists reuse only viewport rows")
local index=300
vm.scroll:SetVerticalScroll(vm.visibleItems[index].top)
Check(vm.rows[1].name:GetText()==vm.visibleItems[index].entry.name,"scrolling projects correct recipe slice")
va.AccountPage:Refresh(vp,{characters={}})
Check(#vm.visibleItems==0,"Core character exclusion respected")
vp.crafting.observedOnly:SetChecked(false)
va.AccountPage:Refresh(vp,{characters={}})
Check(#vm.visibleItems==catalogCount,"catalog stays browsable with no characters in scope")
local coreSaved=vc.Defaults:Copy(vc.Database:GetDB())
local re,rc,rf=BootCore(true,coreSaved); re.TEST_GUID="Player-Test-1"; re.GetProfessions=function() return 1 end
re.GetProfessionInfo=function() error("temporary") end; rf("ADDON_LOADED"); rf("PLAYER_LOGIN"); rf("PLAYER_ENTERING_WORLD")
Check(rc.DataDomains:Get(re.TEST_GUID,"professions").state~="known" and rc.DataDomains:Get(re.TEST_GUID,"professions").data.professions[1].id==197,"Core profile restored and retained on failed native read")
local se,sc,sfire,_,sload=BootCore(false); sfire("ADDON_LOADED"); sfire("PLAYER_LOGIN")
local legacyFields={}; for _,field in ipairs(sc.Fields:GetByConsumer("character-archive")) do legacyFields[field.id]=field end
local legacy={professions={{slot=3,name="Legacy profession"}}}
Check(legacyFields["character.archaeology"].Read(nil,legacy).name=="Legacy profession","Mists secondary-slot fallback remains compatible")
local me,mc,ma,mf,md=Boot(nil,function(env) env.GetProfessionInfo=nil end)
mf("PLAYER_ENTERING_WORLD"); md()
Check(mc.DataDomains:Get(me.TEST_GUID,"professions").state=="unavailable","missing profile API is not known empty")
local le,lc,la=Boot(nil,function(_,core) core._testInitialized=core.IsInitialized; core.IsInitialized=function() return false end end)
Check(not la.initialized and le.YiboCraftingForeverDB==nil,"Core not ready does not create business store")
lc.IsInitialized=lc._testInitialized; lc.Events:Fire("CORE_READY"); Check(la.initialized and la:Initialize(),"late Core readiness and idempotent initialization")
local we,_,wa=Boot(nil,function(env) env.WOW_PROJECT_ID=19 end)
Check(not wa.initialized and we.YiboCraftingForeverDB==nil,"wrong client rejected before store")
local de,dc,da,df,dflush,dd=Boot()
df("PLAYER_ENTERING_WORLD"); dd.shown=true; df("TRADE_SKILL_SHOW"); dflush()
dd.info[1001].learned=nil; da.Scanner:Scan()
Check(da.Scanner:ReportText():match("detail=recipe_fields:1001"),"diagnostic identifies malformed recipe fields")
dd.info[1001].learned=true; de.C_TradeSkillUI.GetProfessionInfoByRecipeID=nil; da.Scanner:Scan()
local diagnostic=da.Scanner:ReportText()
Check(diagnostic:match("detail=recipe_profession:1001 expected=197") and diagnostic:match("GetProfessionInfoByRecipeID=nil"),"missing API explicitly inventoried with failing recipe")
Check(da.Store:Get(de.TEST_GUID).professions[197].recipes[1001].learned,"diagnostic failure retains existing snapshot")
de.C_TradeSkillUI.GetProfessionInfoByRecipeID=function() return {professionID=171} end
da.Scanner:Scan(); Check(da.Scanner:ReportText():match('professionID"=171'),"foreign profession raw metadata captured")
dd.secret=true; da.Scanner:Scan(); Check(not da.Scanner:ReportText():match("Linen Tunic") and da.Scanner:ReportText():match("<restricted>"),"report redacts restricted values before formatting")
dd.secret=nil; de.C_TradeSkillUI.GetProfessionInfoByRecipeID=function() return {professionID=197} end
de.SlashCmdList.YIBOCRAFTING("report")
Check(da.Scanner.reportWindow:IsShown() and da.Scanner.reportWindow.edit:GetText()==da.Scanner:ReportText(),"slash report opens selectable current diagnostics")
local reportWindow=da.Scanner.reportWindow; de.SlashCmdList.YIBOCRAFTING("report")
Check(da.Scanner.reportWindow==reportWindow and #da.Scanner.trace<=24,"report reuses window with bounded session trace")
local xe,xc,xa,xf,xflush,xd=Boot(nil,function(env,_,data)
    data.professionID=2945
    env.GetProfessionInfo=function(index) return "Profession",1,33,75,nil,nil,index==1 and 165 or (index==3 and 129 or 9123) end
    env.C_TradeSkillUI.GetBaseProfessionInfo=function() return {professionID=2945,parentProfessionID=165,sourceCounter=data.sourceCounter} end
    env.C_TradeSkillUI.GetProfessionInfoByRecipeID=function(id)
        return {professionID=id==461692 and 2948 or 2945,parentProfessionID=id==461692 and 197 or 165}
    end
    data.info[461692]={recipeID=461692,name="Shared recipe",learned=false}
    data.rows={1001,461692,1002}; data.membershipCalls={}
    env.C_TradeSkillUI.IsRecipeInSkillLine=function(id,skillLine)
        assert(id==461692 and (skillLine==2945 or skillLine==165),"membership uses actual recipe and open skill line")
        data.membershipCalls[#data.membershipCalls+1]=skillLine
        if data.membershipError then error("membership unavailable") end
        if data.membershipInvalid then return "unknown" end
        if data.membershipChanging then return data.reads%2==0 end
        return skillLine==(data.sharedAt or 0)
    end
end)
xf("PLAYER_ENTERING_WORLD"); xd.shown=true; xf("TRADE_SKILL_SHOW"); xflush()
assert(xa.Store:Get(xe.TEST_GUID),xa.Scanner:ReportText())
local xr=xa.Store:Get(xe.TEST_GUID).professions[165].recipes
Check(xr[1001] and xr[1002] and not xr[461692],"explicit foreign recipe no longer aborts valid leatherworking observations")
Check(not xa.Store:Get(xe.TEST_GUID).professions[197],"foreign metadata never creates tailoring snapshot")
Check(#xd.membershipCalls==4 and xd.membershipCalls[1]==2945 and xd.membershipCalls[2]==165,"both scan passes validate child and parent membership")
xd.sharedAt=2945; Check(xa.Scanner:Scan() and xa.Store:IsFresh(xe.TEST_GUID,165,461692),"shared recipe confirmed in child line belongs to open profession")
Check(xa.Scanner:ReportText():match("arg=461692,2945"),"diagnostics retain both membership arguments")
xd.sharedAt=165; Check(xa.Scanner:Scan() and xa.Store:IsFresh(xe.TEST_GUID,165,461692),"shared recipe confirmed in parent line accepted")
for _,flag in ipairs({"membershipError","membershipInvalid","membershipChanging"}) do
    xd[flag]=true; Check(not xa.Scanner:Scan(),"uncertain membership aborts atomic batch: "..flag)
    Check(xa.Store:Get(xe.TEST_GUID).professions[165].recipes[461692]~=nil,"uncertain membership preserves previous shared facts: "..flag)
    xd[flag]=nil
end
local membership=xe.C_TradeSkillUI.IsRecipeInSkillLine
xe.C_TradeSkillUI.IsRecipeInSkillLine=nil
Check(not xa.Scanner:Scan() and xa.Scanner:ReportText():match("detail=recipe_membership:461692"),"missing membership API fails with precise diagnostic")
xe.C_TradeSkillUI.IsRecipeInSkillLine=function() return "restricted membership" end
local secret=xe.issecretvalue
xe.issecretvalue=function(value) return value=="restricted membership" end
Check(not xa.Scanner:Scan() and not xa.Scanner:ReportText():match("restricted membership"),"restricted membership is not consumed or exposed")
xe.issecretvalue=secret; xe.C_TradeSkillUI.IsRecipeInSkillLine=membership
xd.sharedAt=nil; xd.rows={461692}
Check(not xa.Scanner:Scan() and xa.Scanner.state=="pending","all foreign rows cannot overwrite snapshot as known empty")
Check(xa.Store:Get(xe.TEST_GUID).professions[165].recipes[1001]~=nil,"all foreign rows preserve historical observations")
if arg and arg[1] then
    local savedVariables = {}
    setfenv(assert(loadfile(arg[1])), savedVariables)()
    local real = assert(savedVariables.YiboCraftingForeverDB)
    local id, character = next(real.characters)
    assert(id and not next(real.characters, id), "expected the reconciled single-character snapshot")
    local realEnv, realCore, realAddon = Boot(real)
    local realPanel = realEnv.CreateFrame("Frame")
    realPanel:SetSize(760, 544)
    realAddon.AccountPage:Create(realPanel)
    local syntheticAlt = {id="AuditAlt", name="Audit Alt", realm="Realm"}
    realAddon.Store.db.characters[syntheticAlt.id] = {professions={
        [165]={observedAt=1, recipes={[1294289]=character.professions[165].recipes[1294289]}},
    }}
    local realContext = {characters={{id=id, name="Audit", realm="Realm"},syntheticAlt}}
    realAddon.AccountPage:Refresh(realPanel, realContext)
    Check(#realPanel.crafting.panel.visibleItems==catalogCount, "observations merge with catalog rows without duplicating recipes")
    realPanel.crafting.observedOnly:SetChecked(true)
    realAddon.AccountPage:Refresh(realPanel, realContext)
    local rendered = realPanel.crafting.panel.visibleItems
    local expected = 0
    for _, profession in pairs(character.professions) do
        for _ in pairs(profession.recipes) do expected = expected + 1 end
    end
    Check(#rendered==expected, "reconciled snapshot contributes all observed recipes")
    local statesMatch = true
    for _, item in ipairs(rendered) do
        local row = item.entry
        local details = realAddon.RecipeCatalog[row.professionID][row.id]
        assert(details and #details.products==1 and #details.materials>0 and details.productIcon>0,
            "missing audited metadata: "..row.id)
        local observation = row.observations[id]
        statesMatch = statesMatch and observation.learned==character.professions[row.professionID].recipes[row.id].learned
    end
    Check(statesMatch, "reconciled snapshot preserves each saved learning state")
    local function AuditRecipe(recipeID, first, second)
        local audit = realPanel.crafting
        audit.search:SetValue(tostring(recipeID))
        realAddon.AccountPage:Refresh(realPanel, realContext)
        local row = audit.panel.rows[1]
        Check(audit.panel.visibleItems[1].entry.id==recipeID and row.cells[1]:GetText()==first
            and row.cells[2]:GetText()==second, "reconciled recipe matrix row: "..recipeID)
    end
    local old = "\n"..realAddon:T("FOREVER.OLD")
    AuditRecipe(2152,realAddon:T("UI.LEARNED")..old,realAddon:T("UI.UNKNOWN_SYMBOL"))
    AuditRecipe(1294289,realAddon:T("UI.UNLEARNED")..old,realAddon:T("UI.UNLEARNED")..old)
    local row = realPanel.crafting.panel.rows[1]
    row:Fire("OnEnter")
    local tooltip = realEnv.GameTooltip
    local function TooltipText()
        local lines = {}
        for _, line in ipairs(tooltip.lines) do lines[#lines + 1] = line.text end
        return table.concat(lines, "\n")
    end
    local details = TooltipText()
    Check(tooltip:IsOwned(row) and details:find("成品：半人马护蹄",1,true) and details:find("厚皮",1,true)
        and details:find("图样：半人马护蹄",1,true) and details:find("凄凉之地 - Molkar",1,true)
        and details:find("凄凉之地 - Gorhak",1,true) and details:find("雕刻半人马图腾",1,true),
        "real recipe tooltip shows names for uncached items and the quartermaster locations and costs")
    row:Fire("OnLeave")
    Check(not tooltip:IsShown(), "recipe tooltip closes on leave")
    local hit = row.iconHit
    Check(row.icon:IsShown() and row.icon:GetTexture()==132539 and hit.itemID==274490,
        "recipe row shows the exact product icon")
    hit:Fire("OnEnter")
    Check(tooltip:IsOwned(hit) and tooltip.link=="item:274490", "icon opens the native product tooltip")
    hit:Fire("OnClick","LeftButton")
    Check(tooltip.link=="item:274490", "an uncached product click retains the native item tooltip")
    local itemLink = "|cff0070dd|Hitem:274490:0|h[Centaur Hoofwarmers]|h|r"
    realCore.Client.ReadItemInfo = function(_, itemID)
        if itemID==274490 then return {name="Centaur Hoofwarmers",link=itemLink}, "known" end
    end
    local ref, modified
    realEnv.SetItemRef = function(key, text, button) ref = {key, text, button} end
    realEnv.HandleModifiedItemClick = function() return false end
    hit:Fire("OnClick","LeftButton")
    Check(ref and ref[1]=="item:274490:0" and ref[2]==itemLink and ref[3]=="LeftButton",
        "normal click opens the canonical item link")
    ref = nil
    realEnv.HandleModifiedItemClick = function(link) modified=link; return true end
    hit:Fire("OnClick","LeftButton")
    Check(modified==itemLink and not ref, "native modified click receives the full chat link")
    AuditRecipe(7928,realAddon:T("UI.UNLEARNED")..old,realAddon:T("UI.UNKNOWN_SYMBOL"))
    realPanel.crafting.panel.rows[1]:Fire("OnEnter")
    local trainerHint
    for _, line in ipairs(tooltip.lines) do
        if line.text==realAddon:T("FOREVER.RECIPE_TRAINER_SOURCE") then trainerHint = true end
        assert(not line.text:find("2326",1,true), "trainer IDs stay out of the tooltip")
    end
    Check(trainerHint, "cross-checked Silk Bandage trainer source has no pending marker")
    AuditRecipe(7929,realAddon:T("UI.UNLEARNED")..old,realAddon:T("UI.UNKNOWN_SYMBOL"))
    local originalReadItem = realCore.Client.ReadItemInfo
    realEnv.ITEM_QUALITY_COLORS = { [2]={hex="|cff1eff00"} }
    realCore.Client.ReadItemInfo = function(self, itemID)
        if itemID == 16112 then return {name="手册：厚丝质绷带",quality=2}, "known" end
        return originalReadItem(self, itemID)
    end
    realPanel.crafting.panel.rows[1]:Fire("OnEnter")
    local book = "|cff1eff00《手册：厚丝质绷带》|r"
    local vendorLines, bookLines = 0, 0
    for _, line in ipairs(tooltip.lines) do
        if line.text:find(book,1,true) then bookLines = bookLines + 1 end
        for _, location in ipairs({"阿拉希高地 - 德尼布·沃克", "尘泥沼泽 - 巴莱·洛克维"}) do
            if line.text==realAddon:T("FOREVER.RECIPE_VENDOR_SOURCE",location) then
                vendorLines = vendorLines + 1
            end
        end
    end
    Check(bookLines==1, "native teaching item name appears once, quoted and quality colored")
    Check(vendorLines==2, "both confirmed vendors show a map and name without pending markers")
    local detailRow = realPanel.crafting.panel.rows[1]
    local function ShowCatalogDetail(professionID, recipeID)
        realAddon.RecipeDetails:Bind(detailRow, {professionID=professionID, id=recipeID, name="Test"})
        detailRow:Fire("OnEnter")
        return TooltipText()
    end
    details = ShowCatalogDetail(197, 1297125)
    Check(details:find("希利苏斯 - 米什塔",1,true), "Poison-Tipped Saucer boots resolve Mishta by map and name")
    details = ShowCatalogDetail(197, 435841)
    Check(details:find("奥格瑞玛 - 博亚",1,true) and details:find("达纳苏斯 - 艾琳娜",1,true),
        "Invoker's Cord lists both locations")
    realCore.Client.RequestItemData = function() return true end
    details = ShowCatalogDetail(197, 1213530)
    Check(details:find("成品：吸血鬼披巾（名称参考）",1,true)
        and details:find("其拉丝绸卷（名称参考） ×15",1,true)
        and details:find("《图样：吸血鬼披巾》（名称参考）",1,true),
        "uncached Vampiric Shawl uses explicitly labeled reference names")
    local readWithBook = realCore.Client.ReadItemInfo
    realCore.Client.ReadItemInfo = function(self, itemID)
        if itemID == 234009 then return {name="其拉丝绸卷"}, "known" end
        return readWithBook(self, itemID)
    end
    realCore.ItemResolver:Finish(234009, true)
    Check(TooltipText():find("其拉丝绸卷 ×15",1,true), "native item data refreshes the visible recipe tooltip")
    details = ShowCatalogDetail(164, 2660)
    Check(details:find("成品：劣质磨刀石",1,true) and details:find("学习此专业时一并学会",1,true),
        "Rough Sharpening Stone explains when the recipe is learned")
    Check(realAddon.RecipeCatalog[129][470349].itemVendorsHints[1][2]==17068,
        "a source without matching evidence stays pending")
    realAddon.AccountPage:Refresh(realPanel, {characters={{id=id, name="Audit", realm="Realm"}}, preview=true,
        GetFieldVisible=function(_, field) return field~="recipe" end})
    local hidden = realPanel.crafting.panel.rows[1]
    Check(hidden.recipeDetailEntry==nil and not hidden.icon:IsShown() and not hidden.iconHit:IsShown(),
        "hidden recipe column clears recycled tooltip, icon and hit target")
    Check(#realEnv.TEST_MESSAGES==0, "reconciled observations render without callback failures")
end
local function HasOption(dropdown, value)
    for _, option in ipairs(dropdown.options) do if option.value == value then return option end end
end
Check(c.Characters:SetShortName(roster[1].id, "Short"), "uses a real Core short-name preference")
a.Store.db.characters[alt.id] = altSnapshot
for _, preview in ipairs({false, true}) do
    RefreshSurface(preview, roster)
    ui.search:SetValue("")
    ui.learning:SetValue("all")
    ui.character:SetValue(alt.id)
    ui.profession:SetValue("all")
    RefreshSurface(preview, roster)
    Check(#ui.profession.options == 2 and HasOption(ui.profession, 197) and not HasOption(ui.profession, 129),
        "offline character selection restricts the profession options")
    Check(HasOption(ui.character, roster[1].id).label == "Short" and HasOption(ui.character, alt.id).label == "Alt",
        "picker displays Core short names without realm suffixes")
    Check(Count() > 0 and not matrix.header.cells[2]:IsShown(), "selected character uses one matrix column")
    for index = 1, Count() do Check(Entry(index).professionID == 197, "filtered recipes belong to the selected character's profession") end
    ui.character:SetValue("all")
    ui.profession:SetValue(129)
    RefreshSurface(preview, roster)
    Check(HasOption(ui.character, roster[1].id) and not HasOption(ui.character, alt.id),
        "profession selection restricts the character picker")
end
print("CraftingForever Smoke passed: "..checks.." checks (actual Core/Crafting manifests; simulated client/UI)")
