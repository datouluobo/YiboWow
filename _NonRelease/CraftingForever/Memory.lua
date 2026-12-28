-- Offline only: lua _NonRelease/CraftingForever/Smoke.lua --memory
return function(Boot)
    local function Heap()
        collectgarbage("collect")
        collectgarbage("collect")
        return collectgarbage("count")
    end
    local function Measure(label, run, n)
        local before = Heap()
        collectgarbage("stop")
        local start = os.clock()
        for i = 1, n do run() end
        local ms = (os.clock() - start) * 1000
        local after = collectgarbage("count")
        collectgarbage("restart")
        local retained = Heap()
        print(("%-16s x%d allocated %.1f KiB/op, retained %+.1f KiB total, heap %.1f KiB, %.1f ms/op")
            :format(label, n, (after-before)/n, retained-before, retained, ms/n))
    end
    local e,c,a,fire,flush,d = Boot(nil,function(env)
        -- FrameFixture appends every SetPoint call. Replace an existing anchor
        -- instead, so repeated layout does not retain a history of test calls.
        local methods = getmetatable(env.CreateFrame("Frame")).__index
        function methods:SetPoint(point,...)
            for i,anchor in ipairs(self.points) do
                if anchor[1]==point then self.points[i]={point,...}; return end
            end
            self.points[#self.points+1]={point,...}
        end
        env.hooksecurefunc = env.hooksecurefunc or function() end
        env.C_Spell.GetSpellName = function(id) return "Recipe"..id end
    end)
    assert(a.initialized)
    fire("PLAYER_ENTERING_WORLD"); flush()
    local total, books = 0, {}
    d.rows, d.info = {}, {}
    for pid, recipes in pairs(a.RecipeCatalog) do
        for id, recipe in pairs(recipes) do
            total = total+1
            if pid == 197 then
                d.rows[#d.rows+1] = id
                d.info[id] = {recipeID=id,name="Recipe"..id,learned=true}
                if recipe.teachingItems then books[#books+1] = recipe.teachingItems[1] end
            end
        end
    end
    table.sort(d.rows); table.sort(books)
    print("catalog",total,"tailoring",#d.rows,"books",#books)
    Measure("closed idle",flush,5)
    local function Scan()
        local reads = d.reads
        d.shown=true; fire("TRADE_SKILL_SHOW"); flush()
        assert(d.reads==reads+2 and a.Scanner.state=="partial",a.Scanner.detail)
        d.shown=false; fire("TRADE_SKILL_CLOSE"); flush()
    end
    Measure("first scan",Scan,1)
    Measure("scan",Scan,5)
    d.shown=true; fire("TRADE_SKILL_SHOW"); flush()
    local function Report()
        e.SlashCmdList.YIBOCRAFTING("report"); flush()
        assert(#a.Scanner.trace==24 and a.Scanner:ReportText():find("GetRecipeInfo: arg="))
    end
    Report()
    Measure("report",Report,5)
    a.Scanner.reportWindow:Hide()
    d.shown=false; fire("TRADE_SKILL_CLOSE"); flush()
    assert(c:RegisterAddon("YiboTaskHub",{version="1.0.0",requiredAPI=16}))
    local descriptor
    for _,ref in ipairs(c.Contracts:List("action.opportunities",{major=1})) do
        if ref.providerID=="YiboCrafting:opportunities" then descriptor=ref end
    end
    local request={context={characterID=e.TEST_GUID},trigger="bags",interests={{id=a.Opportunities.INTEREST_IDS.craft}},needs={}}
    for _,id in ipairs(d.rows) do
        local items=a.RecipeCatalog[197][id].products
        if items and items[1] then request.needs[#request.needs+1]={id="item"..id,objectID=items[1]} end
        if #request.needs==4 then break end
    end
    local function Evaluate()
        local result=assert(c.Contracts:Call("YiboTaskHub",assert(descriptor),"Evaluate",request))
        assert(#result.opportunities==3)
    end
    Measure("first offers",Evaluate,1)
    Measure("offers",Evaluate,5)
    local cell=e.CreateFrame("Button")
    local methods=getmetatable(cell).__index
    methods.GetFont=function() return "test" end
    methods.SetAtlas=methods.SetAtlas or function() end
    local hits=0
    local function Corner(_,anchor) if anchor then hits=hits+1 end end
    local function Badges()
        hits=0
        for _,item in ipairs(books) do c.Events:Fire("VAULT_ITEM_CELL_CHANGED_V1",cell,item,Corner) end
        assert(hits>0,"badge not exercised")
    end
    Badges(); print("badge hits",hits)
    Measure("badges",Badges,5)
    e.SlashCmdList.YIBOCRAFTING(""); flush()
    local ui=c.AccountView.frame.instances.crafting.crafting
    local function Matrix()
        c.AccountView:NotifyPageChanged(a.PAGE_ID); flush()
        assert(#ui.panel.visibleItems==total)
    end
    Measure("matrix",Matrix,5)
    local function Search()
        for _,text in ipairs({"半人马护蹄","item:274490"}) do
            ui.search:SetValue(text,true); flush()
            assert(#ui.panel.visibleItems==1 and ui.panel.visibleItems[1].entry.id==1294289)
        end
    end
    Search()
    Measure("search pair",Search,5)
    ui.search:SetValue("",true); flush()
    for i=1,6 do Measure("scan + matrix",Scan,5) end
end
