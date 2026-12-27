-- Lua 5.1 from repository root. Real manifests, synthetic profession evidence.
local Harness = dofile('YiboTaskHub/_NonRelease/Tests/Harness.lua')
local first, second, third = 'Player-Hub-1', 'Player-Alt-A', 'Player-Alt-B'
local provider, interest = 'YiboCrafting:opportunities', 'YiboCrafting:can-craft-for-need'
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
    local profile = {professions={{id=profession,name='Profession',skillLevel=300,maxSkillLevel=450}}}
    local function addAlt(id, order)
        local alt = core.Defaults:Copy(roster[first])
        alt.id,alt.name,alt.seenOrder,alt.realm = id,'Alt'..order,order,'Original'
        local identity = alt.domains.identity.data
        identity.id,identity.name,identity.realm = id,alt.name,alt.realm
        roster[id] = alt
        core.Characters:InvalidateAllCache()
    end
    assert(core.DomainStore:Commit(first,'professions',profile,'known'))
    addAlt(second,2)
    local function switch(...)
        local makers = {}
        for _,id in ipairs({...}) do makers[id] = true end
        for _,id in ipairs({first,second,third}) do
            if roster[id] then
                local learned = makers[id] == true
                local row
                if target == 'Forever' then
                    row={observedAt=h.server,recipes={[recipe]={recipeID=recipe,name='Recipe',learned=learned,observedAt=h.server}}}
                else
                    row={learnedRecipeIDs={},recipeSpellSnapshot={source='IsPlayerSpell',catalogVersion=c.RecipeCatalog.catalogVersion,states={[recipe]=learned}}}
                end
                c.Store.db.characters[id]={professions={[profession]=row}}
            end
        end
        c.RecipeService:NotifyChanged(); h.run(3)
    end
    local needs,opps=h.addon.Needs,h.addon.Opportunities
    local service=assert(core.Contracts:Resolve('action.demands',{major=1}))
    local function add(realm)
        local result=assert(core.Contracts:Call('YiboCrafting',service,'Add',{intent={providerID='YiboCrafting:targets',objectID=recipe,
            scope={mode='account'},conditions={executorMode='any',realmScope=realm,mode='holding',professionID=profession,quantity=2,outputItemID=product}}}))
        assert(result.id); h.run(3)
        return result.id
    end
    local function inspect(id,label,expected)
        local unit=assert(opps.units[provider][interest])
        local actual
        for _,row in ipairs(unit.opportunities) do
            if row.needID==id then
                assert(not actual and #row.who==1, target..' '..label..': unexpected extra crafter')
                actual=row.who[1]
            end
        end
        assert(actual==expected,target..' '..label..': expected '..tostring(expected)..', got '..tostring(actual))
        -- The Hub rejects an empty scope for creation; the source still reports it.
        local normalized=assert(c.GoalTargets:Normalize({intent=needs:Get(id).intent})).intent.scope.characterIDs
        assert(#normalized==(expected and 1 or 0) and normalized[1]==expected,label..': target mismatch')
    end
    switch(first)
    local all=add('all')
    inspect(all,'initial',first)
    switch(second)
    inspect(all,'automatic',second)
    opps:NeedsChanged(); h.run(3)
    inspect(all,'forced',second)
    switch(first); inspect(all,'back',first)
    switch(); inspect(all,'none',nil)
    switch(second); inspect(all,'recovered',second)
    local scoped=add('realm:Original')
    inspect(scoped,'original realm',second)
    switch(first); inspect(scoped,'outside only',nil)
    addAlt(third,3)
    switch(first,third); inspect(scoped,'new alt, current outside',third)
    switch(third); inspect(all,'new alt',third)
    -- No recipe notification or explicit Hub refresh for profession changes.
    assert(core.DomainStore:Commit(third,'professions',{professions={}},'known')); h.run(3)
    inspect(scoped,'profession lost',nil)
    assert(core.DomainStore:Commit(third,'professions',profile,'known')); h.run(3)
    inspect(scoped,'profession restored',third)
    assert(#needs:List()==2 and needs:Get(scoped).intent.conditions.realmScope=='realm:Original')

    -- Direct projections also exercise old intents the editor no longer creates.
    local function project(label,need,expected)
        need.id='fixture'
        local rows=c.Opportunities:Evaluate({context={characterID=first},interests={{id=interest}},needs={need}}).opportunities
        assert(#rows==(expected and 1 or 0) and (not expected or (#rows[1].who==1 and rows[1].who[1]==expected)),target..' '..label)
    end
    local old=core.Defaults:Copy(needs:Get(scoped).intent)
    old.scope.characterIDs={second}
    old.conditions.executorMode=nil
    project('implicit any with original realm',old,third)
    old.conditions.realmScope=nil
    project('legacy fixed list',old,nil)
    old.scope.characterIDs={third}
    project('legacy listed crafter',old,third)
    old.conditions.realmScope='realm:'
    project('invalid realm',old,nil)
    old.conditions.realmScope=nil
    old.scope.characterIDs={}
    project('legacy empty list',old,nil)
    old.scope={mode='character',characterID=second}
    old.conditions.executorMode='character'
    project('specified unavailable',old,nil)
    switch(second,third)
    project('specified restored',old,second)
    local item={providerID='YiboVault:targets',objectID=product,scope={mode='account',characterIDs={first}},
        conditions={professionID=profession,executorMode='any',realmScope='all'}}
    project('external fixed list',item,nil)
    item.scope.characterIDs={third}
    project('external allowed',item,third)
    assert(#item.scope.characterIDs==1 and item.scope.characterIDs[1]==third)
    print(target,'CandidateChange passed')
end
run('Mists',164,21161,17193)
run('Forever',129,7929,6451)
