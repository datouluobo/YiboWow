local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
for _, target in ipairs({ "Retail", "Mists" }) do
    local env, core, fire, flush = Boot(target)
    local createFrame = env.CreateFrame
    env.CreateFrame = function(kind, ...)
        local frame = createFrame(kind, ...)
        if kind == "PlayerModel" then
            function frame:SetDisplayInfo(id) self.displayID = id; self.displayWrites = (self.displayWrites or 0) + 1 end
            function frame:ClearModel() self.displayID = nil end
            function frame:SetCamera(value) self.camera = value end
            function frame:SetPortraitZoom(value) self.zoom = value end
            function frame:SetCamDistanceScale(value) self.distance = value end
            function frame:RefreshCamera() self.cameraRefreshes = (self.cameraRefreshes or 0) + 1 end
        end
        return frame
    end
    fire("ADDON_LOADED"); fire("PLAYER_LOGIN"); flush()
    assert(core:IsInitialized())
    assert(core:RegisterAddon("YiboBeastPaths", { requiredAPI = 14, version = "1.11.0" }))
    local ns = { pets = { [10] = { mapID = 371 } },
        routeNodeTooltips = { [10] = { npcID = 50998 } } }
    local targetChunk = assert(loadfile("YiboHunterPets/" .. target .. "/Target.lua"))
    setfenv(targetChunk, env); targetChunk("YiboHunterPets", ns)
    env.C_Map = { GetMapInfo = function(id) if id == 371 then return { name = "Test map" } end end }
    for _, name in ipairs({ "OfflinePetSnapshot", "OfflinePetCoreGate", "OfflinePetPage", "OfflinePetRenderer" }) do
        local chunk = assert(loadfile("YiboHunterPets/Stable/" .. name .. ".lua"))
        setfenv(chunk, env); chunk("YiboHunterPets", ns)
    end
    assert(ns.CheckOfflinePetCore(core))
    local root = { offlinePets = { schema = 1, target = target, characters = {
        ["fixture"] = { active = { capturedAt = 100, completeness = "complete", coverage = "synthetic", sourceBuild = "fixture", items = { { slotID = 1, name = "Pet", family = "Wolf", displayID = 123, creatureID = 50998 } } },
            stable = { capturedAt = 100, completeness = "complete", coverage = "synthetic", sourceBuild = "fixture", items = { { slotID = 6, name = "Stable pet", family = "Cat", icon = 456 } } },
            lastAttempt = { status = "unverified", at = 200 } },
    } } }
    local text = function(key, ...) if select("#", ...) > 0 then return key .. " " .. tostring((...)) end; return key end
    local invalidations = 0
    ns.CreateMaintenanceSettingsPanel = function() return 1 end
    local page = ns.OfflinePetPage.New(core, root, target, ns.CreateOfflinePetRenderer(core, text), text,
        function() invalidations = invalidations + 1 end)
    assert(page:Start()); assert(page:Start())
    assert(core.CharacterCleanup:GetOwners().YiboBeastPaths)
    local definition = core.AccountView._pages["yibo-beastpaths-offline-pets"]
    assert(definition)
    assert(definition.settings and definition.settings.CreateSettingsPanel == ns.CreateMaintenanceSettingsPanel)
    local parent = env.CreateFrame("Frame")
    definition.Create(parent, { preview = false })
    local container = parent
    definition.Refresh(container, { preview = true, characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    definition.Refresh(container, { characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    parent = container.ybpSurfaces.main
    assert(not container.ybpSurfaces.preview:IsShown() and parent:IsShown())
    assert(parent.cards and #parent.cards >= 2)
    assert(parent.headers[1].text:match("OFFLINE_GROUP") and not parent.headers[1].text:match("UNVERIFIED"))
    assert(parent.cards[1].entry.pet.name == "Pet" and parent.cards[2].entry.pet.name == "Stable pet")
    assert(parent.cards[1].model.displayID == 123 and parent.cards[1].model:IsShown())
    assert(parent.cards[1].model.camera == 0 and parent.cards[1].model.zoom == 0 and parent.cards[1].model.distance == 1.5)
    parent.cards[1].model:Fire("OnModelLoaded")
    assert(parent.cards[1].model.cameraRefreshes == 2)
    local modelWrites = parent.cards[1].model.displayWrites
    definition.Refresh(container, { characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    assert(parent.cards[1].model.displayWrites == modelWrites, "unchanged models must not reload")
    assert(not parent.cards[2].model:IsShown() and parent.cards[2].unknown:IsShown())
    assert(parent.cards[2].icon:IsShown() and not parent.cards[1].icon:IsShown())
    assert(parent.detail.info.text:find("STABLE_SOURCE_MAP_CATALOG Test map", 1, true))
    ns.routeNodeTooltips[11], ns.pets[11] = { npcID = 50998 }, { mapID = 999 }
    definition.Refresh(container, { characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    assert(not parent.detail.info.text:find("STABLE_SOURCE_MAP_CATALOG", 1, true), "ambiguous catalog maps must remain unknown")
    ns.routeNodeTooltips[11], ns.pets[11] = nil, nil
    parent.cards[2]:Fire("OnClick")
    definition.Refresh(container, { characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    assert(parent.detail.info.text:find("Stable pet", 1, true))
    assert(parent.detail.info.text:find("STABLE_SOURCE_MAP", 1, true))
    parent.familySelect.onValueChanged("Wolf")
    definition.Refresh(container, { characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    assert(parent.cards[1].entry.pet.name == "Pet" and not parent.cards[2]:IsShown())
    parent.familySelect.onValueChanged("")
    parent.search:InputText("Stable")
    definition.Refresh(container, { characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    assert(parent.cards[1].entry.pet.name == "Stable pet" and not parent.cards[2]:IsShown())
    assert(not parent.cards[1].model:IsShown() and parent.cards[1].model.displayID == nil and parent.cards[1].unknown:IsShown())
    parent.search:InputText("")
    local originalItems = root.offlinePets.characters.fixture.stable.items
    local many = {}
    for i = 1, 65 do many[i] = { slotID = i + 5, name = "Pet " .. i, family = "Cat", displayID = 100 + i } end
    root.offlinePets.characters.fixture.stable.items = many
    parent.scroll:SetHeight(300)
    definition.Refresh(container, { characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    assert(#parent.cards < 30, "visible model pool must stay bounded")
    parent.scroll:SetVerticalScroll(1800)
    assert(parent.cards[1].entry.pet.slotID > 6, "scroll must rebind pooled cards")
    parent.scroll:SetVerticalScroll(0)
    local pooled = #parent.cards
    for i = 1, 3 do
        parent.scroll:SetVerticalScroll(1800)
        parent.scroll:SetVerticalScroll(0)
    end
    assert(#parent.cards == pooled, "scrolling must reuse model controls")
    root.offlinePets.characters.fixture.stable.items = originalItems
    assert(not parent.maintenanceView and not parent.businessTabs)
    local preview = env.CreateFrame("Frame")
    definition.Create(preview, { preview = true })
    definition.Refresh(preview, { preview = true, characters = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" } } })
    preview = preview.ybpSurfaces.preview
    assert(preview.lines[1].text:find("Hunter", 1, true))
    assert(preview.lines[2].text:find("OFFLINE_GROUP", 1, true))
    assert(#preview.previewCells >= 2)
    assert(preview.previewCells[1].entry.pet.name == "Pet")
    assert(preview.previewCells[2].entry.pet.name == "Stable pet")
    assert(preview.previewCells[1].model.displayID == 123)
    assert(preview.previewCells[2].icon:IsShown())
    assert(root.offlinePets.characters.fixture.stable.items[1].name == "Stable pet")
    root.offlinePets.characters.other = ns.OfflinePetSnapshot.Copy(root.offlinePets.characters.fixture)
    root.offlinePets.characters.other.stable.items[1].name = "Other pet"
    local pair = { { id = "fixture", class = "HUNTER", name = "Hunter", realm = "Realm" },
        { id = "other", class = "HUNTER", name = "Other", realm = "Realm" } }
    definition.Refresh(container, { preview = true, characters = pair })
    local sharedPreview = container.ybpSurfaces.preview
    local hunterNames = 0
    for _, line in ipairs(sharedPreview.lines) do
        if line:IsShown() and line.text and (line.text:find("Hunter", 1, true) or line.text:find("Other", 1, true)) then hunterNames = hunterNames + 1 end
    end
    assert(hunterNames == 2, "preview must show every eligible hunter")
    local originalPreviewItems = root.offlinePets.characters.fixture.stable.items
    local previewMany = {}
    for i = 1, 66 do previewMany[i] = { slotID = i + 5, name = "Preview " .. i, displayID = 100 + i } end
    root.offlinePets.characters.fixture.stable.items = previewMany
    sharedPreview.scroll:SetHeight(300)
    definition.Refresh(container, { preview = true, characters = pair })
    assert(#sharedPreview.previewCells < 30, "preview must reuse a bounded model pool")
    sharedPreview.scroll:SetVerticalScroll(500)
    assert(sharedPreview.previewCells[1].entry.pet.slotID > 6, "preview scroll must show later pets")
    sharedPreview.scroll:SetVerticalScroll(0)
    root.offlinePets.characters.fixture.stable.items = originalPreviewItems
    definition.Refresh(container, { characters = pair })
    -- DEV-018: the first option is the account-wide "All hunters" view.
    assert(#parent.characterSelect.options == 3 and parent.characterSelect.options[1].value == "__all__")
    parent.characterSelect.onValueChanged("other")
    definition.Refresh(container, { characters = pair })
    local otherVisible = false
    for _, card in ipairs(parent.cards) do
        if card.entry and card.entry.pet.name == "Other pet" then otherVisible = true end
    end
    assert(otherVisible)
    root.offlinePets.characters.other = nil
    local originalStore = root.offlinePets
    root.offlinePets = "unknown future store"
    assert(page:Start())
    definition.Refresh(container, { characters = {} })
    assert(parent.headers[1].text == "OFFLINE_STORE_INVALID")
    assert(root.offlinePets == "unknown future store")
    root.offlinePets = originalStore
    assert(definition.GetPreviewFields().pets == true)
    assert(definition.SetPreviewFieldVisible("pets", false))
    assert(root.settings.previewColumns.pets == false and not definition.GetPreviewFields().pets)
    local cleanup = core.CharacterCleanup:GetOwners().YiboBeastPaths
    assert(cleanup.Delete({ id = "fixture" }, {}, { replay = true, deletedAt = 50 }))
    assert(invalidations == 1 and root.offlinePets.characters.fixture.stable ~= nil)
end
print("OfflinePetRealCoreSpec: Retail and Mists registration and synthetic page rendering passed")
