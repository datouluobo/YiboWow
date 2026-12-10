local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    for _, language in ipairs({ "zhCN", "enUS" }) do
        local _, core, event, flush = Boot(target, nil, nil, function(env)
            env.GetLocale = function() return language end
            env.UIParent:SetSize(1280, 720)
        end)
        event("ADDON_LOADED")
        event("PLAYER_LOGIN")
        flush()
        local view = core.AccountView
        local function Register(owner, id, order, title)
            if not core.Registry:Get(owner) then
                assert(core:RegisterAddon(owner, { requiredAPI = 15 }))
            end
            assert(view:RegisterPage(owner, {
                id = id, title = title or id, order = order,
                Create = function() end, Refresh = function() end,
            }))
        end
        Register("YiboTodo", "todo")
        Register("YiboRoster", "roster")
        Register("YiboBuilds", "builds")
        Register("YiboQuestBlocker", "quest-blocker")
        Register("YiboTaskHub", "task-hub")
        Register("YiboVault", "vault")
        Register("YiboCrafting", "crafting")
        Register("YiboMounts", "mounts")
        Register("YiboBeastPaths", "pets")
        Register("YiboLegacy", "legacy")
        Register("YiboAltoBoss", "boss.b", nil, "A")
        Register("YiboAltoBoss", "boss.a", nil, "Z")
        Register("YiboAltoBoss", "boss.first", 10)
        Register("NavigationFixture", "ungrouped")

        view:Toggle("overview")
        flush()
        local frame = view.frame
        local function CheckOrder(expected)
            local ids = {}
            for _, button in ipairs(frame.navButtons) do
                if button:IsShown() then ids[#ids + 1] = button.pageID end
            end
            local shown = table.concat(ids, " ")
            assert(shown == expected, target .. "/" .. language .. ": " .. shown)
        end
        local expected = "overview characters builds roster quest-blocker task-hub todo "
            .. "boss.first boss.a boss.b legacy crafting vault pets mounts ungrouped help about"
        CheckOrder(expected)
        for index, key in ipairs({ "NAV.ACCOUNT", "NAV.ACTIONS", "NAV.PROGRESS",
            "NAV.RESOURCES", "NAV.COLLECTIONS", "NAV.OTHER", "NAV.HELP" }) do
            local heading = frame.navHeadings[index]
            assert(heading:IsShown() and heading:GetText() == core:Text(key), key)
        end

        frame.navToggle:Fire("OnClick")
        assert(frame.navMode == "icons" and not frame.navHeadings[1]:IsShown())
        CheckOrder(expected)
        frame.navToggle:Fire("OnClick")

        view:GetSettings().pages.mounts = false
        assert(view:UnregisterPage("pets"))
        view:RefreshPage()
        CheckOrder((expected:gsub(" pets mounts", "")))
        assert(frame.navHeadings[5]:GetText() == core:Text("NAV.OTHER") and not frame.navHeadings[7]:IsShown())
        Register("YiboBeastPaths", "pets")
        CheckOrder((expected:gsub(" mounts", "")))
        assert(frame.navHeadings[5]:GetText() == core:Text("NAV.COLLECTIONS") and frame.navHeadings[7]:IsShown())
    end
end

print("PASS account navigation groups and order: 3 targets x 2 languages")
