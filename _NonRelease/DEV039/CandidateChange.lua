-- Diagnostic, not an assertion that a missing suggestion is correct.
-- Lua 5.1 from repository root. Real manifests, synthetic profession evidence.
local Harness = dofile('YiboTaskHub/_NonRelease/Tests/Harness.lua')
local first, second = 'Player-Hub-1', 'Player-Alt-A'
local function run(target, profession, recipe, product)
    local h = Harness.Boot(target)
    h.env.GetServerTime = function() return h.server end
    for line in io.lines('YiboCrafting/YiboCrafting_'..target..'.toc') do
        line = line:gsub('\r','')
        if line:match('%.lua$') then h.load('YiboCrafting/'..line:gsub('\\','/'),'YiboCrafting') end
    end
    h.event('ADDON_LOADED','YiboCrafting'); h.event('PLAYER_LOGIN')
    local c, core = h.env.YiboCrafting, h.core
    local roster = core.Database:GetDB().characters.byID
    local alt = core.Defaults:Copy(roster[first])
    alt.id,alt.name,alt.seenOrder = second,'Alt',2
    alt.domains.identity.data.id,alt.domains.identity.data.name = second,'Alt'
    roster[second] = alt
    for _,id in ipairs({first,second}) do
        roster[id].domains.professions = {state='known',revision=1,updatedAt=h.server,schemaVersion=1,
            data={professions={{id=profession,name='Profession',skillLevel=300,maxSkillLevel=450}}}}
    end
    core.Characters:InvalidateAllCache()
    local function switch(maker)
        for _,id in ipairs({first,second}) do
            local row
            if target == 'Forever' then
                row={observedAt=h.server,recipes={[recipe]={recipeID=recipe,name='Recipe',learned=id==maker,observedAt=h.server}}}
            else
                row={learnedRecipeIDs={},recipeSpellSnapshot={source='IsPlayerSpell',catalogVersion=c.RecipeCatalog.catalogVersion,states={[recipe]=id==maker}}}
            end
            c.Store.db.characters[id]={professions={[profession]=row}}
        end
        c.RecipeService:NotifyChanged(); h.run(3)
    end
    switch(first)
    local needs,opps=h.addon.Needs,h.addon.Opportunities
    local service=assert(core.Contracts:Resolve('action.demands',{major=1}))
    local result=assert(core.Contracts:Call('YiboCrafting',service,'Add',{intent={providerID='YiboCrafting:targets',objectID=recipe,
        scope={mode='account'},conditions={executorMode='any',realmScope='all',mode='holding',professionID=profession,quantity=2,outputItemID=product}}}))
    assert(result.id); h.run(3)
    local function inspect(label,expected)
        local intent=needs:Get(result.id).intent
        local normalized=assert(needs:Normalize(intent)).intent
        assert(#normalized.scope.characterIDs==1 and normalized.scope.characterIDs[1]==expected)
        local unit=opps.units['YiboCrafting:opportunities']['YiboCrafting:can-craft-for-need']
        local rows=unit and unit.opportunities or {}
        local actual
        for _,row in ipairs(rows) do if row.needID==result.id then actual=row.who[1] end end
        print(target,label,'saved',table.concat(intent.scope.characterIDs,','),'eligible',expected,'suggested',actual or 'NONE')
        assert(#needs:List()==1)
        return actual==expected
    end
    assert(inspect('initial',first))
    switch(second)
    local automatic=inspect('after-switch',second)
    opps:NeedsChanged(); h.run(3)
    local forced=inspect('after-refresh',second)
    return automatic and forced
end
local m=run('Mists',164,21161,17193)
local f=run('Forever',129,7929,6451)
assert(m and f,'eligible crafter did not follow the learned-recipe change')
