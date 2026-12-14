local BootCore = dofile("_NonRelease/CoreForever/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end
local function Boot(saved, configure, manifest, localeCase)
    local e, core, fire, _, load = BootCore(true, localeCase and localeCase.savedCore)
    if localeCase then e.GetLocale = function() return localeCase.client end end
    e.TEST_GUID = "Player-Test-1"
    e.GetServerTime = function() return 200000 end
    e.IsLoggedIn = function() return true end
    fire("ADDON_LOADED"); fire("PLAYER_LOGIN")
    local data = { money = 123456, reads = 0 }
    e.GetMoney = function()
        data.reads = data.reads + 1
        if data.fail then error("unavailable") end
        if data.change then return data.money + data.reads end
        return data.money
    end
    e.issecretvalue = function(v) return data.secret and v == data.money end
    e.YiboCurrencyDB = { sentinel = "mists" }; e.YiboCurrencyForeverDB = saved
    if configure then configure(e, core, data) end
    local manifestVersion
    for line in io.lines("YiboCurrency/" .. (manifest or "YiboCurrency_Forever.toc")) do
        line = line:gsub("\r", "")
        manifestVersion = manifestVersion or line:match("^## Version:%s*(%S+)")
        if line:match("%.lua$") then load("YiboCurrency/" .. line:gsub("\\", "/"), "YiboCurrency") end
    end
    fire("ADDON_LOADED", "YiboCurrency")
    local function Flush()
        for i = 1, 15 do
            if #e.TEST_TIMERS == 0 then return end
            local pending = e.TEST_TIMERS; e.TEST_TIMERS = {}
            for _, timer in ipairs(pending) do timer[2]() end
        end
        error("timer loop")
    end
    return e, core, e.YiboCurrency, fire, Flush, data, manifestVersion
end
-- Forever 0.2.1 replaced the single-character balance panel with the shared cross-character matrix
-- (CHANGELOG 0.2.1): rows are catalog entries, columns are currency/total/characters, and session or
-- Vault details are in the balance cell tooltip. These helpers read that real UI.
local function MatrixRow(panel, id)
    for _, row in ipairs(panel.currencyRows or {}) do
        if row:IsShown() and row.entry and row.entry.id == id then return row end
    end
end
local function ShownRows(panel)
    local ids = {}
    for _, row in ipairs(panel.currencyRows or {}) do if row:IsShown() and row.entry then ids[#ids + 1] = row.entry.id end end
    return ids
end
local function CharacterIndex(core, panel, character)
    local name = core.Characters:DisplayName(character or core.Characters:GetCurrent(), { nameMode = "short" })
    for index, column in ipairs(panel.currencyHeaders or {}) do
        if index > 2 and column:IsShown() and column.label:GetText() == name then return index end
    end
end
local function Cell(core, panel, id, character)
    local row, index = MatrixRow(panel, id), CharacterIndex(core, panel, character)
    return row and index and row.cells[index]
end
local function TotalCell(panel, id) local row = MatrixRow(panel, id); return row and row.cells[2] end
local function CellTip(env, core, panel, id, character)
    local row, index = MatrixRow(panel, id), CharacterIndex(core, panel, character)
    local hit = row and index and row.goalHits and row.goalHits[index]
    if not hit then return nil end
    hit:Fire("OnEnter")
    return env.GameTooltip.lines or {}
end
local function TipValue(lines, label)
    for _, line in ipairs(lines or {}) do if line.label == label then return line.value end end
end
local function Muted(core, cell)
    local muted, color = core.UITheme.Colors.muted, cell and cell.textColor
    return color ~= nil and color[1] == muted[1] and color[2] == muted[2] and color[3] == muted[3]
end
local function SessionText(env, core, addon, panel)
    return TipValue(CellTip(env, core, panel, "money"), addon:T("FOREVER.SESSION_TITLE"))
end
local e,c,a,fire,flush,d,manifestVersion = Boot()
Check(a.initialized and manifestVersion and a.VERSION == manifestVersion, "Forever manifest starts")
Check(e.YiboCurrencyDB.sentinel == "mists" and not e.YiboCurrencyDB.settings, "Mists store untouched")
-- Since Forever 0.2.0 both targets share Common/GoalTargets.lua (CHANGELOG: shared currency goal provider).
Check(not a.Migration and not a.VaultIntegration and a.GoalTargets
    and #a.Catalog == 1 and a.Catalog[1].id == "money", "Forever catalog contains only confirmed money")
Check(not a.Store:Get(e.TEST_GUID) and not a.Scanner:Scan(true) and d.reads == 0, "no scans before world entry")
e.SlashCmdList.YCU(""); flush()
local panel = c.AccountView.frame.instances.currency
Check(c.AccountView.activePageID == "currency" and TotalCell(panel, "money"):GetText() == a:T("FOREVER.CUSTOM_UNKNOWN")
    and not CharacterIndex(c, panel), "unknown displayed rather than zero")
Check(a.Store:GetSessionChange(e.TEST_GUID, a.Store:Get(e.TEST_GUID)) == nil, "unknown session is not reported as zero")
fire("PLAYER_ENTERING_WORLD"); flush()
local row,state = a.Store:Get(e.TEST_GUID)
local sessionBaseline = d.money
Check(row.moneyCopper == 123456 and state == "known", "positive money read and committed")
Check(SessionText(e, c, a, panel) == a:T("FOREVER.SESSION_UNCHANGED"), "first verified observation sets session baseline")
local balanceText = Cell(c, panel, "money"):GetText()
Check(balanceText == a.AccountPage:Format(d.money) and TipValue(CellTip(e, c, panel, "money"),
    c.Characters:DisplayName(c.Characters:GetCurrent(), { nameMode = "short" })) == balanceText, "exact gold silver copper in cell and tooltip")
a:RefreshCurrencyPage(panel, { characters = {} })
Check(not CharacterIndex(c, panel) and TotalCell(panel, "money"):GetText() == a:T("FOREVER.CUSTOM_UNKNOWN"), "Core character exclusion respected")
c.AccountView:NotifyPageChanged("currency"); flush()
Check(panel.currencyToolbar.refresh.label:GetText() == a:T("FOREVER.REFRESH"), "Core button label")
row.moneyCopper = 999
Check(a.Store:Get(e.TEST_GUID).moneyCopper == 123456, "detached public snapshot")
Check(not a.Store:Get("Other"), "other characters excluded")
local before = d.reads
for i=1,20 do fire("PLAYER_MONEY") end
flush(); Check(d.reads - before == 2, "money burst coalesced")
d.money = 654321; fire("PLAYER_MONEY"); flush()
Check(a.Store:Get(e.TEST_GUID).moneyCopper == 654321, "money changes update")
local function SessionIs(text, key, deltaCopper)
    local prefix = a:T(key, tostring(math.floor(math.abs(deltaCopper) / 10000)) .. " ")
    return text ~= nil and text:sub(1, #prefix) == prefix and text:match("UI%-GoldIcon") ~= nil
end
Check(SessionIs(SessionText(e, c, a, panel), "FOREVER.SESSION_GAIN", d.money - sessionBaseline), "positive session net uses exact signed denomination")
for _, flag in ipairs({ "fail", "change", "secret" }) do
    d[flag] = true; e.SlashCmdList.YCU("scan")
    row,state = a.Store:Get(e.TEST_GUID)
    Check(row.moneyCopper == 654321 and state == "error", "error preserves previous snapshot: " .. flag)
    d[flag] = false
end
for _, value in ipairs({ -1, 0/0, math.huge, 1.5, 9007199254740992 }) do
    d.money = value; a.Scanner:Scan(true)
    Check(a.Store:Get(e.TEST_GUID).moneyCopper == 654321, "invalid money rejected")
end
d.money = 0; fire("PLAYER_ENTERING_WORLD"); flush()
row,state = a.Store:Get(e.TEST_GUID)
Check(row.moneyCopper == 654321 and state == "stale", "entry zero not certified by delay")
e.SlashCmdList.YCU("scan")
Check(a.Store:Get(e.TEST_GUID).moneyCopper == 0 and select(2,a.Store:Get(e.TEST_GUID)) == "known", "manual true zero committed")
flush()
Check(SessionIs(SessionText(e, c, a, panel), "FOREVER.SESSION_LOSS", d.money - sessionBaseline), "session net includes spending down to zero")
fire("PLAYER_LEAVING_WORLD"); flush()
before = d.reads; fire("PLAYER_MONEY"); flush()
Check(d.reads == before and select(2,a.Store:Get(e.TEST_GUID)) == "stale", "outside world never reads; prior snapshot stale")
fire("PLAYER_ENTERING_WORLD"); flush(); fire("PLAYER_MONEY"); flush()
Check(select(2,a.Store:Get(e.TEST_GUID)) == "known", "native event confirms zero")
Check(SessionIs(SessionText(e, c, a, panel), "FOREVER.SESSION_LOSS", d.money - sessionBaseline), "world transition preserves the session baseline")
c.AccountView.frame:Hide(); Check(c.AccountView:ShowPreview("currency", e.Minimap), "Core preview opens")
-- Since 0.2.1 session details live in the current-character cell tooltip (no preview exclusion is specified),
-- so the preview check covers the shared snapshot and the hidden toolbar/refresh only.
Check(Cell(c, panel, "money"):GetText()==a.AccountPage:Format(0) and not panel.currencyToolbar:IsShown(),
    "same balance snapshot in preview without the refresh toolbar")
local archiveFields = c.Fields:GetByConsumer("character-archive")
local goldField
for _, field in ipairs(archiveFields) do if field.id == "character.money" then goldField = field end end
local goldValue, goldState = c.ArchiveFields:GetCell(c.Characters:GetCurrent(),goldField)
Check(goldValue==0 and goldState=="known" and goldField.defaultPreviewVisible,"Core archive resolves confirmed zero through Currency provider")
c.AccountView:HidePreview(); c.AccountView:Toggle("currency")
local saved = c.Defaults:Copy(e.YiboCurrencyForeverDB)
local e2,c2,a2,f2,fl2,d2 = Boot(saved)
row,state = a2.Store:Get(e2.TEST_GUID)
Check(row.moneyCopper == 0 and state == "stale", "save restored as stale until new observation")
e2.SlashCmdList.YCU(""); fl2()
local panel2=c2.AccountView.frame.instances.currency
local function Session2() return SessionText(e2, c2, a2, panel2) end
Check(Cell(c2, panel2, "money"):GetText() == a2.AccountPage:Format(0) and Muted(c2, Cell(c2, panel2, "money")),
    "restored zero balance displayed as historical")
Check(Session2() == a2:T("FOREVER.SESSION_UNAVAILABLE") and saved.sessionStart == nil,
    "historical balance restores without inventing a session baseline")
e2.TEST_GUID = nil; f2("PLAYER_ENTERING_WORLD"); fl2()
Check(d2.reads == 0, "missing GUID prevents save")
e2.TEST_GUID = "Player-Test-1"; f2("BAG_UPDATE_DELAYED"); fl2()
Check(a2.Store:Get(e2.TEST_GUID).moneyCopper == 123456, "late identity recovered")
Check(Session2() == a2:T("FOREVER.SESSION_UNCHANGED"), "new session starts at its own first verified balance")
d2.money = 7; f2("PLAYER_MONEY")
a2.Store:Delete({id=e2.TEST_GUID}); fl2()
Check(not a2.Store:Get(e2.TEST_GUID), "cleanup cancels queued scan and removes cache")
f2("PLAYER_MONEY"); fl2()
Check(a2.Store:Get(e2.TEST_GUID).moneyCopper == 7, "subsequent native fact can repopulate")
Check(Session2() == a2:T("FOREVER.SESSION_UNCHANGED"), "cleanup also resets the active character baseline")
a2.Store:Delete({id=e2.TEST_GUID},{replay=true,deletedAt=199999})
Check(a2.Store:Get(e2.TEST_GUID).moneyCopper == 7, "cleanup replay preserves newer local observation")
local copperBaseline = d2.money
d2.money = 5; f2("PLAYER_MONEY"); fl2()
local copperLoss = Session2()
Check(copperLoss and copperLoss:sub(1, #a2:T("FOREVER.SESSION_LOSS", "0 ")) == a2:T("FOREVER.SESSION_LOSS", "0 ")
    and copperLoss:match("0?" .. (copperBaseline - d2.money) .. " |TInterface\\MoneyFrame\\UI%-CopperIcon"), "negative copper change remains visible")
f2("PLAYER_LOGOUT"); fl2()
Check(Session2() == a2:T("FOREVER.SESSION_UNAVAILABLE"), "logout discards the session baseline")
for _, mutate in ipairs({
    function(db) db.schema = 2 end,
    function(db) db.clientScope.projectID = 19 end,
    function(db) db.clientScope.scope = "account" end,
    function(db) db.characters["Other"] = {moneyCopper=-1,observedAt=1} end,
    function(db) db.settings.previewColumns = false end,
}) do
    local bad = c.Defaults:Copy(saved); mutate(bad)
    local _,_,addon = Boot(bad)
    Check(not addon.initialized and not addon.Store.db, "invalid schema/scope stays untouched")
end
for _, cap in ipairs({ "localization", "character-name-format", "account-surface-budget", "character-cleanup" }) do
    local env,_,addon = Boot(nil,function(_,core)
        local original = core.HasCapability
        core.HasCapability = function(self,name,minimum) if name == cap then return false end; return original(self,name,minimum) end
    end)
    Check(not addon.initialized and env.YiboCurrencyForeverDB == nil, "missing Core capability stops before DB: " .. cap)
end
local badEnv,_,bad = Boot(nil, function(env) env.WOW_PROJECT_ID = 19 end)
Check(not bad.initialized and badEnv.YiboCurrencyForeverDB == nil and not badEnv.SlashCmdList.YCU, "wrong client rejected before storage and slash registration")
local le,lc,la,lf,lflush = Boot(nil,function(_,core) core._currencyTestInitialized = core.IsInitialized; core.IsInitialized = function() return false end end)
Check(not la.initialized and le.YiboCurrencyForeverDB == nil, "Core not ready stops before save")
lc.IsInitialized = lc._currencyTestInitialized
lc.Events:Fire("CORE_READY"); Check(la.initialized, "late Core readiness starts target")
local saveDB, entry = la.Store.db, lc.Entry
Check(la:Initialize() and la.Store.db == saveDB and lc.Entry == entry, "initialization idempotent")
local ne,_,na = Boot(nil,function(_,core) core.Locale = nil end)
Check(not na.initialized and ne.YiboCurrencyForeverDB == nil, "missing Locale gives bootstrap diagnostic without writing")
local de,dc,da,df = Boot(nil,nil,"YiboCurrency_Mists.toc")
df("PLAYER_LOGIN")
Check(de.YiboCurrencyDB.sentinel == "mists" and not de.YiboCurrencyDB.settings and not da.CoreIntegration.initialized and not de.SlashCmdList.YCU, "forced Mists manifest cannot write or register on Forever")
local he,_,ha = Boot(nil,nil,"YiboCurrency.toc")
Check(ha == nil and he.YiboCurrencyForeverDB == nil and not he.YiboCurrencyDB.settings and not he.SlashCmdList.YCU, "default manifest is diagnostic only")
for _, case in ipairs({ {"zhCN","auto","zh"}, {"enUS","auto","en"}, {"zhCN","en","en"}, {"enUS","zh","zh"} }) do
    local coreSave = c.Defaults:Copy(c.Database:GetDB()); coreSave.settings.language = case[2]
    local env, core, addon, native, drain = Boot(nil,nil,nil,{client=case[1],savedCore=coreSave})
    native("PLAYER_ENTERING_WORLD"); drain(); env.SlashCmdList.YCU(""); drain()
    local page = core.AccountView.frame.instances.currency
    Check(core.Locale:GetLanguage() == case[3] and page.currencyHeaders[1].label:GetText() == addon:T("CURRENCY.CURRENCY_219994")
        and Cell(core, page, "money"):GetText() == addon.AccountPage:Format(env.GetMoney()), "language mode " .. case[1] .. "/" .. case[2])
    Check(#core.Locale:GetMissingEnglish("YiboCurrency") == 0 and not page.currencyToolbar.label:GetText():match("%[YiboCurrency:"), "target resources complete")
end
local me,_,ma,mf,mflush,md = Boot()
me.GetMoney = nil; mf("PLAYER_ENTERING_WORLD"); mflush()
Check(not ma.Store:Get(me.TEST_GUID) and select(2,ma.Store:Get(me.TEST_GUID)) == "error", "missing native API is not zero")
me.GetMoney = function() return 50 end; me.IsLoggedIn = function() return false end
Check(not ma.Scanner:Scan(true) and not ma.Store:Get(me.TEST_GUID), "logged-out read blocked")
me.IsLoggedIn = function() return true end; me.GetMoney = function() return 9007199254740991 end
Check(ma.Scanner:Scan(true) and ma.Store:Get(me.TEST_GUID).moneyCopper == 9007199254740991, "largest exact integer retained")
local ie,ic,ia,ifire,iflush,items = Boot(nil,function(env, _, data)
    data.itemCount=3
    env.StaticPopup_Show=function() return {} end
    env.C_Item.GetItemInfo=function(id)
        if id==1234 then return "Native token", "|Hitem:1234:0|h[Native token]|h" end
    end
    env.C_Item.GetItemCount=function(id, bank, uses, reagent, account)
        assert(bank==false and uses==false and reagent==false and account==false)
        data.itemReads=(data.itemReads or 0)+1
        if id==2345 then return data.otherCount end
        assert(id==1234)
        return data.itemCount
    end
end)
ifire("PLAYER_ENTERING_WORLD"); iflush()
ie.SlashCmdList.YCU(""); iflush()
local host=ie.CreateFrame("Frame",nil,ie.UIParent)
host:SetWidth(550)
-- 0.2.0+: custom items are managed in the shared Core-settings catalog panel (Common/Settings.lua).
local settingsContext={notifyPageChanged=function() ic.AccountView:NotifyPageChanged("currency") end}
settingsContext.refreshPanel=function() ia:CreateSettingsPanel(host,settingsContext) end
settingsContext.refreshPanel()
local settingsPanel=host.ycuSettings
local picker=settingsPanel.itemPicker
picker.IsVisible=picker.IsShown
local function CatalogRow(itemID)
    for _,catalogRow in ipairs(settingsPanel.rows or {}) do
        if catalogRow:IsShown() and catalogRow.entry.isCustom and catalogRow.itemID==itemID then return catalogRow end
    end
end
Check(not CatalogRow(1234),"empty custom catalog has no selectable item")
picker:SetValue("Native token"); picker:Resolve("add")
Check(not ic.ItemConfirmation.active and not ia.Store:Items()[1234],"custom field requires an item ID")
picker:SetValue("1234"); picker:Resolve("add")
Check(ic.ItemConfirmation.active and not ia.Store:Items()[1234],"resolved native item waits for confirmation")
ie.StaticPopupDialogs.YIBO_CORE_ITEM_CONFIRM.OnAccept(nil,ic.ItemConfirmation.active); iflush()
local ip=ic.AccountView.frame.instances.currency
local function ItemCell(itemID) return Cell(ic, ip, "item:"..itemID) end
local function ItemTip(itemID) return CellTip(ie, ic, ip, "item:"..itemID) end
local carriedLabel, itemSessionLabel = ia:T("FOREVER.CUSTOM_CARRIED"), ia:T("FOREVER.CUSTOM_SESSION")
local historicalCarried = carriedLabel.." · "..ia:T("FOREVER.HISTORICAL_BALANCE")
Check(ia.Store:Items()[1234]=="Native token" and ItemCell(1234):GetText()==tostring(items.itemCount),"confirmed ID appears with the native quantity")
Check(TipValue(ItemTip(1234),itemSessionLabel)=="0","first valid count establishes the session baseline")
Check(CatalogRow(1234),"added item immediately appears in the managed catalog")
picker:SetValue("1234"); picker:Resolve("add")
Check(not ic.ItemConfirmation.active and picker.preview:GetText()==ia:T("CURRENCY.THIS_ITEM_IS_ALREADY_IN_THE_CURRENCY_CATALOG_52D88F"),"duplicate item ID is rejected")
local firstItemCount=items.itemCount
items.itemCount=7
ifire("BAG_UPDATE_DELAYED"); iflush()
Check(ItemCell(1234):GetText()=="7" and TipValue(ItemTip(1234),itemSessionLabel)==string.format("%+.0f",items.itemCount-firstItemCount),
    "item increases are shown relative to the first count")
items.itemCount,items.fail=0,true
ifire("BAG_UPDATE_DELAYED"); iflush()
Check(ItemCell(1234):GetText()=="0" and ia.Store:Get(ie.TEST_GUID).moneyCopper==123456,"confirmed zero item count survives separate gold read failure")
Check(TipValue(ItemTip(1234),itemSessionLabel)==string.format("%.0f",items.itemCount-firstItemCount),"confirmed zero reports a decrease even when gold cannot be read")
ifire("PLAYER_MONEY"); iflush()
Check(ItemCell(1234):GetText()=="0" and TipValue(ItemTip(1234),carriedLabel)=="0","unrelated money event does not make a verified zero stale")
items.itemCount=nil
ifire("BAG_UPDATE_DELAYED"); iflush()
Check(ItemCell(1234):GetText()=="0" and Muted(ic, ItemCell(1234)) and TipValue(ItemTip(1234),historicalCarried)=="0",
    "item read failure retains last count as historical")
Check(TipValue(ItemTip(1234),itemSessionLabel)==ia:T("FOREVER.CUSTOM_NO_SESSION"),"a stale count has no current session change")
local savedItems=ic.Defaults:Copy(ie.YiboCurrencyForeverDB)
local re,_,ra=Boot(savedItems)
Check(ra.Store:Items()[1234]=="Native token" and ra.Store:GetItemCount(re.TEST_GUID,1234)==0,"catalog and observation restore independently")
Check(select(3,ra.Store:GetItemCount(re.TEST_GUID,1234))==nil,"session baseline is not persisted")
ic.AccountView.frame:Hide()
local function PreviewRows() return table.concat(ShownRows(ip), ",") end
local function Hover(id) return ia:IsMonitored(ia:GetCatalogEntry(id)) end
Check(ic.AccountView:ShowPreview("currency",ie.Minimap) and PreviewRows()=="money",
    "custom items are excluded from preview by default")
Check(ia:SetCurrencyDisplay("item:1234","hover",true) and Hover("item:1234") and Hover("money"),
    "enabling item preview does not change the money selection")
ic.AccountView:HidePreview()
Check(ic.AccountView:ShowPreview("currency",ie.Minimap) and PreviewRows()=="money,item:1234",
    "money and item counts share the matrix")
local matrixAlt = {id="CurrencyMatrixAlt", name="Alt", realm="Realm"}
local altCopper = 20000
ia.Store.db.characters[matrixAlt.id] = {moneyCopper=altCopper,observedAt=1}
ia:RefreshCurrencyPage(ip,{preview=true,surfaceAvailableWidth=620,characters={ic.Characters:GetCurrent(),matrixAlt}})
Check(Cell(ic,ip,"money",matrixAlt):GetText()==ia.AccountPage:Format(altCopper) and Muted(ic,Cell(ic,ip,"money",matrixAlt))
    and Cell(ic,ip,"item:1234",matrixAlt):GetText()==ia:T("FOREVER.CUSTOM_UNKNOWN"),
    "offline balance is historical and missing item observations are unknown")
Check(TotalCell(ip,"item:1234"):GetText()=="0" and Muted(ic,TotalCell(ip,"item:1234")),"partial total is marked even when the observed count is zero")
ia.Store.db.characters[matrixAlt.id] = nil
Check(ia:SetCurrencyDisplay("money","hover",false) and Hover("item:1234") and not Hover("money")
    and not ia:SetCurrencyDisplay("item:01234","hover",true),"money and item choices are independent and use canonical field IDs")
ic.AccountView:HidePreview()
Check(ic.AccountView:ShowPreview("currency",ie.Minimap) and PreviewRows()=="item:1234",
    "item-only preview uses the available area")
picker:SetValue("")
settingsContext.refreshPanel()
CatalogRow(1234):Fire("OnClick")
Check(picker.input:GetText()=="1234" and not ic.ItemConfirmation.active,"catalog selection fills the picker without removing anything")
picker:Resolve("remove")
Check(ic.ItemConfirmation.active and ia.Store:Items()[1234],"removal waits for confirmation")
ie.StaticPopupDialogs.YIBO_CORE_ITEM_CONFIRM.OnAccept(nil,ic.ItemConfirmation.active); iflush()
Check(not ia.Store:Items()[1234] and not ia.Store.db.settings.previewColumns["item:1234"]
    and ia.Store.db.itemSnapshots[ie.TEST_GUID][1234].count==0 and not CatalogRow(1234),
    "removal refreshes the catalog and clears its preview preference while retaining history")
items.itemCount=0
Check(ia:AddCatalogItem({itemID=1234,name="Native token"}),"removed item can be tracked again")
iflush()
Check(select(3,ia.Store:GetItemCount(ie.TEST_GUID,1234))==0,"re-adding establishes a fresh baseline at confirmed zero")
items.itemCount=2
ifire("PLAYER_LEAVING_WORLD"); iflush()
Check(select(3,ia.Store:GetItemCount(ie.TEST_GUID,1234))==nil,"world transition hides the delta while the count is stale")
ifire("PLAYER_ENTERING_WORLD"); iflush()
Check(select(3,ia.Store:GetItemCount(ie.TEST_GUID,1234))==2,"entering another map preserves a zero baseline")
items.otherCount=5
assert(ia:AddCatalogItem({itemID=2345,name="Second token"}))
iflush()
items.otherCount=4
ifire("BAG_UPDATE_DELAYED"); iflush()
Check(select(3,ia.Store:GetItemCount(ie.TEST_GUID,1234))==2 and select(3,ia.Store:GetItemCount(ie.TEST_GUID,2345))==-1,
    "tracked items have independent session baselines")
ifire("PLAYER_LOGOUT"); iflush()
ifire("PLAYER_ENTERING_WORLD"); iflush()
Check(select(3,ia.Store:GetItemCount(ie.TEST_GUID,1234))==0 and select(3,ia.Store:GetItemCount(ie.TEST_GUID,2345))==0,
    "logout clears the baselines without removing tracked items")
ic.AccountView:HidePreview(); ic.AccountView:Toggle("currency"); iflush()
local vaultLabels={ia:T("FOREVER.CUSTOM_VAULT_EQUIPPED"),ia:T("FOREVER.CUSTOM_VAULT_BANK")}
local function TokenTip() return ItemTip(1234) end
local function VaultLines(lines)
    local found={}
    for _,line in ipairs(lines or {}) do
        for _,label in ipairs(vaultLabels) do
            if line.label and line.label:sub(1,#label)==label then found[#found+1]=line end
        end
    end
    return found
end
local lines=TokenTip()
Check(#VaultLines(lines)==0 and TipValue(lines,carriedLabel)=="2","unavailable Vault leaves carried item details usable")
assert(ic:RegisterAddon("YiboVault",{version="fixture",requiredAPI=13}))
local equipped,bank={completedScan=true,status="known-empty"},{completedScan=true,status="stale"}
local requested,fail,bankSupported
local bankStaleCount=4
local service={
    name="vault.items",kind="service",providerID="YiboVault:inventory",version={major=1,minor=0},
    methods={
        HasCapability=function(request)
            return request.name~="source.bank" or bankSupported
        end,
        Query=function(request)
            if fail then error("fixture failure") end
            requested=request
            return {coverage={equipment={[ie.TEST_GUID]={locations={equipment=equipped}}},
                bank={[ie.TEST_GUID]={locations={["5"]=bank}}}},totals={bySource={bank=bankStaleCount}}}
        end,
    },
}
local ref=assert(ic.Contracts:Register("YiboVault",service))
lines=TokenTip()
Check(#VaultLines(lines)==0 and requested==nil,"older Vault contract is ignored")
assert(ic.Contracts:Unregister("YiboVault",ref))
service.version.minor=1
ref=assert(ic.Contracts:Register("YiboVault",service))
bankSupported=true
lines=TokenTip()
Check(requested.itemID==1234 and requested.scope.characterIDs[1]==ie.TEST_GUID and #requested.sources==2
    and requested.includeStale and requested.identityMode=="item-id","late Vault discovery queries exact item and current character")
local vault=VaultLines(lines)
Check(#vault==2 and vault[1].label==vaultLabels[1] and vault[1].value=="0"
    and vault[2].label==vaultLabels[2].." · "..ia:T("FOREVER.HISTORICAL_BALANCE") and vault[2].value==tostring(bankStaleCount),
    "complete empty equipment and stale bank counts are labeled separately")
bank.completedScan=false
vault=VaultLines(TokenTip())
Check(vault[2] and vault[2].value==ia:T("FOREVER.CUSTOM_UNKNOWN"),"incomplete bank coverage does not show a partial total or a zero")
bankSupported=false
vault=VaultLines(TokenTip())
Check(#requested.sources==1 and requested.sources[1]=="equipment" and #vault==1 and vault[1].label==vaultLabels[1],"only supported sources are queried")
fail=true
lines=TokenTip()
Check(#VaultLines(lines)==0 and ItemCell(1234):GetText()=="2" and TipValue(lines,carriedLabel)=="2","provider failure preserves independent carried count")
assert(ic.Contracts:Unregister("YiboVault",ref))
Check(#VaultLines(TokenTip())==0,"provider removal drops optional details on the next hover")
-- The main-page item search was removed with the single-character page in 0.2.1 (Docs: 双端货币目标-第三批交付);
-- remaining coverage: both tracked items stay visible from cache without extra native scans.
local itemReads=items.itemReads
ic.AccountView:NotifyPageChanged("currency"); iflush()
Check(ItemCell(1234):GetText()=="2" and ItemCell(2345) and items.itemReads==itemReads,
    "page refresh shows both cached items without native scans")
print("CurrencyForever Smoke passed: " .. checks .. " checks (actual Core/Currency manifests, simulated client/UI)")
