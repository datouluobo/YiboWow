local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")

-- Purpose groups the sidebar must use (Docs/UI视觉系统与页面准则.md). Kept
-- literal so a regrouping in AccountView is caught here.
local GROUPS = {
    { key = "NAV.ACCOUNT", pages = { "overview", "characters" }, addons = { "YiboBuilds", "YiboRoster" } },
    { key = "NAV.ACTIONS", addons = { "YiboQuestBlocker", "YiboTaskHub", "YiboTodo" } },
    { key = "NAV.PROGRESS", addons = { "YiboAltoBoss", "YiboHunterPets", "YiboLegacy", "YiboLegendary", "YiboReputation" } },
    { key = "NAV.RESOURCES", addons = { "YiboCrafting", "YiboCurrency", "YiboMail", "YiboVault" } },
    { key = "NAV.COLLECTIONS", addons = { "YiboBeastPaths", "YiboMounts", "YiboTransmog" } },
    { key = "NAV.OTHER", addons = {} },
    { key = "NAV.HELP", pages = { "help", "release-notes", "about" } },
}
local GROUP_OF = {}
for index, group in ipairs(GROUPS) do
    for _, name in ipairs(group.addons or {}) do GROUP_OF[name] = index end
end
local OTHER = 6

-- Registered fixture pages only (discovery entries excluded), frozen order.
local REGISTERED = "overview characters builds roster quest-blocker taskhub todo "
    .. "boss.first boss.a boss.b legacy crafting vault pets mounts ungrouped help release-notes about"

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
        local fixtures = {}
        local function Register(owner, id, order, title)
            if not core.Registry:Get(owner) then
                assert(core:RegisterAddon(owner, { requiredAPI = 15 }))
            end
            assert(view:RegisterPage(owner, {
                id = id, title = title or id, order = order,
                Create = function() end, Refresh = function() end,
            }))
            fixtures[id] = { id = id, addonName = owner, order = order }
        end
        Register("YiboTodo", "todo")
        Register("YiboRoster", "roster")
        Register("YiboBuilds", "builds")
        Register("YiboQuestBlocker", "quest-blocker")
        Register("YiboTaskHub", "taskhub")
        Register("YiboVault", "vault")
        Register("YiboCrafting", "crafting")
        Register("YiboMounts", "mounts")
        Register("YiboBeastPaths", "pets")
        Register("YiboLegacy", "legacy")
        Register("YiboAltoBoss", "boss.b", nil, "A")
        Register("YiboAltoBoss", "boss.a", nil, "Z")
        Register("YiboAltoBoss", "boss.first", 10)
        Register("NavigationFixture", "ungrouped")

        -- Expected sidebar: fixed group pages, then registered fixtures plus
        -- catalog discovery entries (supported on this target, page not
        -- registered, not hidden) sorted by owner, order, id, the same
        -- derivation NavigationDiscoverySpec relies on.
        local function Expected()
            local settings = view:GetSettings().pages
            local buckets = {}
            for index in ipairs(GROUPS) do buckets[index] = {} end
            local function Add(page)
                local bucket = buckets[GROUP_OF[page.addonName] or OTHER]
                bucket[#bucket + 1] = page
            end
            for id, page in pairs(fixtures) do
                if view._pages[id] and settings[id] ~= false then Add(page) end
            end
            local discovered = {}
            for _, addon in ipairs(core.AddonCatalog) do
                local id = addon.accountPageID
                if id and not view._pages[id] and settings[id] ~= false then
                    Add({ id = id, addonName = addon.name })
                    discovered[id] = true
                end
            end
            local ids, headings = {}, {}
            for index, group in ipairs(GROUPS) do
                local bucket = buckets[index]
                table.sort(bucket, function(left, right)
                    if left.addonName ~= right.addonName then return left.addonName < right.addonName end
                    if (left.order or 100) ~= (right.order or 100) then return (left.order or 100) < (right.order or 100) end
                    return left.id < right.id
                end)
                local before = #ids
                for _, id in ipairs(group.pages or {}) do ids[#ids + 1] = id end
                for _, page in ipairs(bucket) do ids[#ids + 1] = page.id end
                if #ids > before then headings[#headings + 1] = group.key end
            end
            return table.concat(ids, " "), headings, discovered
        end

        view:Toggle("overview")
        flush()
        local frame = view.frame
        local function Check(registeredOrder, compact)
            local expected, headings, discovered = Expected()
            local ids, registered, discoveries = {}, {}, 0
            for _, button in ipairs(frame.navButtons) do
                if button:IsShown() then
                    ids[#ids + 1] = button.pageID
                    if button.discoveryAddon then
                        assert(discovered[button.pageID], target .. "/" .. language .. ": unexpected discovery " .. button.pageID)
                        discoveries = discoveries + 1
                    else
                        registered[#registered + 1] = button.pageID
                    end
                end
            end
            local shown = table.concat(ids, " ")
            assert(shown == expected, target .. "/" .. language .. ": " .. shown .. "\n  expected: " .. expected)
            assert(table.concat(registered, " ") == registeredOrder,
                target .. "/" .. language .. " registered: " .. table.concat(registered, " "))
            local wanted = 0
            for _ in pairs(discovered) do wanted = wanted + 1 end
            assert(discoveries == wanted, target .. "/" .. language .. ": discovery count")
            if compact then
                assert(frame.navMode == "icons" and not frame.navHeadings[1]:IsShown())
                return
            end
            for index, key in ipairs(headings) do
                local heading = frame.navHeadings[index]
                assert(heading:IsShown() and heading:GetText() == core:Text(key), target .. "/" .. language .. ": " .. key)
            end
            assert(not frame.navHeadings[#headings + 1] or not frame.navHeadings[#headings + 1]:IsShown(),
                target .. "/" .. language .. ": extra heading")
        end
        Check(REGISTERED)

        frame.navToggle:Fire("OnClick")
        Check(REGISTERED, true)
        frame.navToggle:Fire("OnClick")

        view:GetSettings().pages.mounts = false
        assert(view:UnregisterPage("pets"))
        view:RefreshPage()
        Check((REGISTERED:gsub(" pets mounts", "")))
        Register("YiboBeastPaths", "pets")
        view:RefreshPage()
        Check((REGISTERED:gsub(" mounts", "")))
    end
end

print("PASS account navigation groups and order: 3 targets x 2 languages")
