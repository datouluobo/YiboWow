local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")

for _, locale in ipairs({ "zhCN", "enUS" }) do
    local session = Harness.Boot({
        client = "Mists", locale = locale, coreRoot = "YiboCore", coreManifest = "YiboCore_Mists.toc",
        addons = {{ root = "YiboBuilds", name = "YiboBuilds", manifest = "YiboBuilds_Mists.toc" }},
        configure = function(env)
            local frameMethods = getmetatable(env.UIParent).__index
            frameMethods.SetInventoryItem = function() end
            frameMethods.NumLines = function() return 0 end
        end,
    })
    local core, builds = session.Core, session.env.YiboBuilds
    local characters = {}
    for index = 1, 14 do
        local character = {
            id = "Player-1920-" .. index, name = locale == "zhCN" and "风暴" or "Jade",
            realm = locale == "zhCN" and "莫格莱尼" or "Mograine", class = "SHAMAN", level = 90,
        }
        builds.Snapshot:EnsureCharacter(character)
        characters[index] = character
    end
    local longRealm = locale == "zhCN" and "永夜港翡翠梦境守护者远征军" or "TheSha'tarRoleplayingRealm"
    core.AccountView:Toggle("builds")
    assert(not core.AccountView._pages.builds.lastError, core.AccountView._pages.builds.lastError)
    local panel = assert(core.AccountView.frame.instances.builds)
    local context = { characters = characters, scope = "all", surfaceAvailableHeight = 610 }
    local function Resize(width)
        context.surfaceAvailableWidth = width
        builds.AccountPage.Refresh(panel, context)
        return panel.buildsRoster:GetWidth()
    end

    local mediumWidth = Resize(960)
    assert(mediumWidth >= 160 and panel.buildsRoster:IsShown(), "the medium viewport gives short names a readable list")
    local wideWidth = Resize(1220)
    assert(wideWidth >= mediumWidth + 20, "the list uses spare width even when the visible names are short")
    assert(panel.buildsRoster.rows[1].realm:IsShown() and panel.buildsBuild:IsShown(),
        "a cross-realm list keeps the realm line and leaves room for the build pane")
    characters[#characters].realm = longRealm
    assert(Resize(1220) > wideWidth, "long realm names can take more than the comfortable list width")
    panel.buildsRoster.rows[2]:GetScript("OnClick")(panel.buildsRoster.rows[2])
    core.Database:GetDB().characterDisplay[characters[2].id] = { shortName = "JD" }
    Resize(740)
    assert(panel.buildsCharacterPicker.options[2].label == "JD-" .. characters[2].realm)
    assert(panel.buildsRoster.rows[2].tooltipTitle == characters[2].name .. "-" .. characters[2].realm)
    assert(not panel.buildsRoster:IsShown() and panel.buildsCharacterPicker:IsShown()
        and panel.buildsCharacterPicker.value == characters[2].id, "narrow view preserves selection in the dropdown")
    Resize(1220)
    assert(panel.buildsRoster:IsShown() and not panel.buildsCharacterPicker:IsShown()
        and panel.buildsSelectedID == characters[2].id, "the list restores the selected character")
    print("Builds Mists roster layout passed: " .. locale)
end
