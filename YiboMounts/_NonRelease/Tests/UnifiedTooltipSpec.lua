local NS = dofile('YiboMounts/_NonRelease/Tests/LoadAddon.lua')
local db = NS:EnsureDB()
assert(db.settings.collectionStatus.showName and db.settings.collectionStatus.showSource and db.settings.collectionStatus.showCost)
local s = db.settings.collectionStatus
local record = NS.Catalog:GetBySpellID(1285725)
assert(record)
local entries = NS.SourceFormatter:FormatAll(record)
assert(entries[1].cost == '¥120')
NS.CollectionState.Get = function() return true end
NS.CollectionState.IsJournalSpell = function() return true end
NS.CollectionState.GetJournalMountName = function() return 'Test mount' end
local tip = { lines = {} }
function tip:AddLine(text) self.lines[#self.lines + 1] = text end
function tip:Show() end
local function reset() tip.lines = {}; NS.Tooltip:ClearMarker(tip) end
NS.Tooltip:ApplySpellID(tip, 1285725, 'SetMountBySpellID', 'mount')
assert(#tip.lines == 3, 'journal source, cost, status')
reset(); s.showSource = false
NS.Tooltip:ApplySpellID(tip, 1285725, 'SetMountBySpellID', 'mount')
assert(#tip.lines == 2 and tip.lines[1]:find('¥120',1,true), 'cost independent')
reset(); s.showCost = false
NS.Tooltip:ApplySpellID(tip, 1285725, 'SetMountBySpellID', 'mount')
assert(#tip.lines == 1, 'status independent')
reset(); s.showCollected = false
NS.Tooltip:ApplySpellID(tip, 1285725, 'SetMountBySpellID', 'mount')
assert(#tip.lines == 0, 'all disabled')
print('Unified tooltip basic checks passed')
local original = NS.Catalog.GetBySpellID
local multi = { status = 'verified', primarySourceID = 'a', sources = {
  {sourceID='a', type='vendor', path={{kind='custom', labels={enUS='Vendor A'}}}, requirements={price={enUS='10g'}}},
  {sourceID='b', type='vendor', path={{kind='custom', labels={enUS='Vendor B'}}}, requirements={price={enUS='20g'}}},
} }
NS.Catalog.GetBySpellID = function(self, id) if id == 777 then return multi end return original(self,id) end
s.showCollected = false
for _, source in ipairs({false, true}) do
  for _, cost in ipairs({false, true}) do
    reset(); s.showSource, s.showCost = source, cost
    NS.Tooltip:ApplySpellID(tip, 777, 'SetMountBySpellID', 'mount')
    assert(#tip.lines == (source and 2 or 0) + (cost and 2 or 0), 'source/cost combination')
    if cost and not source then assert(tip.lines[1]:find('Vendor A',1,true) and tip.lines[2]:find('Vendor B',1,true), 'cost retains route') end
  end
end
YiboMountsDB = { settings = { collectionStatus = { showCollected = false, showUncollected = true } } }
local migrated = NS:EnsureDB().settings.collectionStatus
assert(migrated.showCollected == false and migrated.showUncollected == true and migrated.showName and migrated.showSource and migrated.showCost, 'old settings preserved')
print('Multiple route and migration checks passed')
