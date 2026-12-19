-- Player release notes runtime (Docs/玩家更新说明规范.md §4.3, §5): version
-- parsing, data validation and target filtering, the §5.1 decision table,
-- popup timing/combat deferral, seen records, locale fallback and the
-- 「更新说明」 page, on every Core target.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/ReleaseNotesSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local PROJECTS = { Retail = 1, Mists = 19, Forever = 18 }

local function Text(zh, en) return { zh = zh, en = en } end
local function Release(version, extra)
    local release = { version = version, date = "2026-12-" .. version:match("(%d+)$"),
        fixed = { Text("修复 " .. version, "Fixed " .. version) } }
    for key, value in pairs(extra or {}) do release[key] = value end
    return release
end
-- Generated-file shape (§4.3): newest first, at most five, all displayable.
local function AddonData(target, current, versions)
    local releases = {}
    for _, version in ipairs(versions) do releases[#releases + 1] = Release(version) end
    return { format = 1, target = target, current = current, releases = releases }
end

local function ExistingStore(target, seen)
    return { schemaVersion = 13, clientScope = { target = target, projectID = PROJECTS[target] },
        releaseNotes = seen and { seen = seen } or nil }
end

local function Start(target, saved, notes, configure)
    local env, core, event, flush = Boot(target, saved, nil, function(env)
        env.YiboReleaseNotes = notes
        if configure then configure(env) end
    end)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD")
    return env, core, event, flush
end

local function PopupGroups(core)
    local popup = core.ReleaseNotesPopup
    return popup:IsShown() and popup.frame.groups or nil
end
local function Versions(group)
    local list = {}
    for _, release in ipairs(group.releases) do list[#list + 1] = release.version end
    return table.concat(list, ",")
end
local function TextsUnder(frame)
    local list = {}
    for _, regions in pairs(frame.releaseNotePool or {}) do
        if type(regions) == "table" then
            for _, region in ipairs(regions) do
                if region.shown and region.text then list[#list + 1] = region.text end
            end
        end
    end
    return table.concat(list, "\n")
end

-- 1. Pure helpers ---------------------------------------------------------
do
    local env, core = Start("Mists", nil, nil)
    local Notes = core._private.ReleaseNotes
    local P, C = Notes.ParseVersion, Notes.CompareVersions
    Check(table.concat(P("1.9.1-api1"), ".") == "1.9.1", "suffix stripped")
    Check(table.concat(P("2"), ".") == "2.0.0", "missing segments are 0")
    Check(table.concat(P("v0.8"), ".") == "0.8.0", "v prefix")
    Check(table.concat(P("1.2.3.4"), ".") == "1.2.3", "only three segments")
    Check(P("api1") == nil and P(nil) == nil and P(3) == nil, "non-version rejected")
    Check(C(P("1.10.0"), P("1.9.9")) > 0, "numeric, not lexical")
    Check(C(P("1.9.1-api1"), P("1.9.1-api2")) == 0, "suffix ignored in comparison")

    -- Target filter, format, malformed data, release window.
    local source = {
        YiboMail = AddonData("Mists", "1.9.1-api1", { "1.9.1-api1", "1.9.0-api1" }),
        YiboForeverOnly = AddonData("Forever", "0.8.1", { "0.8.1" }),
        YiboFuture = { format = 2, target = "Mists", current = "1.0.0", releases = { Release("1.0.0") } },
        YiboBroken = { format = 1, target = "Mists", current = "1.0.0", releases = "oops" },
        YiboNoCurrent = { format = 1, target = "Mists", releases = { Release("1.0.0") } },
        YiboString = "not a table",
        YiboMixed = { format = 1, target = "Mists", current = "2.0.3", releases = {
            Release("2.0.4"),                                         -- newer than current: dropped
            "bad", { version = 7 }, { version = "2.0.3", date = "x" }, -- malformed / empty: dropped
            { version = "2.0.2", added = { { zh = "" }, 5, { en = "Only English" } } },
            { version = "2.0.1", notice = Text("提示", nil) },
            Release("2.0.0"), Release("1.9.9"), Release("1.9.8"), Release("1.9.7"),
        } },
    }
    source[42] = AddonData("Mists", "1.0.0", { "1.0.0" })
    local entries = Notes.Collect(source, "Mists")
    local byName = {}
    for _, entry in ipairs(entries) do byName[entry.name] = entry end
    Check(byName.YiboMail and #byName.YiboMail.releases == 2, "valid Mists entry kept")
    Check(not byName.YiboForeverOnly, "other target ignored")
    Check(not byName.YiboFuture, "unknown format skipped")
    Check(not byName.YiboBroken and not byName.YiboNoCurrent and not byName.YiboString, "malformed addons skipped")
    Check(#entries == 2, "numeric addon keys skipped")
    local mixed = byName.YiboMixed
    Check(mixed and #mixed.releases == 5, "at most five releases")
    Check(Versions(mixed) == "2.0.2,2.0.1,2.0.0,1.9.9,1.9.8", "bad releases dropped, newest first")
    Check(#mixed.releases[1].added == 1 and mixed.releases[1].added[1].en == "Only English", "bad items dropped")
    Check(mixed.releases[2].notice and mixed.releases[2].notice.zh == "提示", "notice-only release kept")
    Check(#Notes.Collect(nil, "Mists") == 0 and #Notes.Collect(source, nil) == 0, "missing input tolerated")

    -- §5.1 decision table on normalized entries.
    local data = Notes.Collect({
        A = AddonData("Mists", "1.3.0", { "1.3.0", "1.2.0", "1.1.0" }),
        B = AddonData("Mists", "2.0.0-api1", { "2.0.0-api1" }),
    }, "Mists")
    local fresh = Notes.Decide(data, {}, true)
    Check(#fresh.show == 0 and fresh.silent.A == "1.3.0" and fresh.silent.B == "2.0.0-api1", "fresh install: silent record")
    local first = Notes.Decide(data, {}, false)
    Check(#first.show == 2 and Versions(first.show[1]) == "1.3.0" and first.shown.A == "1.3.0", "first use: current only")
    local upgrade = Notes.Decide(data, { A = "1.1.0", B = "2.0.0-api1" }, false)
    Check(#upgrade.show == 1 and upgrade.show[1].name == "A" and Versions(upgrade.show[1]) == "1.3.0,1.2.0", "upgrade: (seen, current]")
    Check(next(upgrade.silent) == nil, "unchanged addon not rewritten")
    local newcomer = Notes.Decide(data, { A = "1.3.0" }, false)
    Check(#newcomer.show == 0 and newcomer.silent.B == "2.0.0-api1", "new addon: silent record")
    local downgrade = Notes.Decide(data, { A = "1.4.0", B = "2.0.0-api1" }, false)
    Check(#downgrade.show == 0 and downgrade.silent.A == "1.3.0", "downgrade: no popup, record updated")
    local resuffixed = Notes.Decide(data, { A = "1.3.0", B = "2.0.0-api0" }, false)
    Check(#resuffixed.show == 0 and resuffixed.silent.B == "2.0.0-api1", "same numbers: no popup, exact version recorded")
    local nothingNew = Notes.Decide(Notes.Collect({ A = AddonData("Mists", "1.5.0", { "1.3.0" }) }, "Mists"), { A = "1.3.0" }, false)
    Check(#nothingNew.show == 0 and nothingNew.silent.A == "1.5.0", "upgrade without notes: silent record")
    local corrupt = Notes.Decide(data, { A = "garbage" }, false)
    Check(#corrupt.show == 0 and corrupt.silent.A == "1.3.0", "unparseable record treated as new addon")
end

-- 2. Lifecycle on every target -----------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local other = target == "Mists" and "Forever" or "Mists"
    local function Notes(coreCurrent, mailCurrent)
        return {
            YiboCore = AddonData(target, coreCurrent, { coreCurrent, "1.27.0", "1.26.0" }),
            YiboMail = AddonData(target, mailCurrent, { mailCurrent, "1.9.0-api1" }),
            YiboOther = AddonData(other, "9.9.9", { "9.9.9" }),
        }
    end

    -- Fresh install: nothing shown, everything recorded.
    local env, core, event, flush = Start(target, nil, Notes("1.28.0", "1.9.1-api1"))
    Check(core.Database.freshInstall == true, target .. ": fresh install detected")
    Check(not core.ReleaseNotesPopup:IsShown(), target .. ": no popup before the delay")
    flush()
    Check(not core.ReleaseNotesPopup:IsShown(), target .. ": fresh install silent")
    local seen = core.db.releaseNotes.seen
    Check(seen.YiboCore == "1.28.0" and seen.YiboMail == "1.9.1-api1" and seen.YiboOther == nil, target .. ": fresh records, other target ignored")
    Check(core.db.schemaVersion == 13, target .. ": no schema bump")
    -- Reload in the same session must not evaluate again.
    event("PLAYER_ENTERING_WORLD"); flush()
    Check(not core.ReleaseNotesPopup:IsShown(), target .. ": once per session")

    -- Existing store, feature used for the first time: current versions only.
    env, core, event, flush = Start(target, ExistingStore(target), Notes("1.28.0", "1.9.1-api1"))
    Check(core.Database.freshInstall == false, target .. ": existing store")
    Check(next(core.db.releaseNotes.seen) == nil, target .. ": nothing recorded before the popup")
    local delay = env.TEST_TIMERS[#env.TEST_TIMERS][1]
    Check(delay == core._private.ReleaseNotes.SHOW_DELAY and delay >= 2, target .. ": delayed after entering world")
    flush()
    local groups = PopupGroups(core)
    Check(groups and #groups == 2, target .. ": first-use popup")
    Check(groups[1].name == "YiboCore" and Versions(groups[1]) == "1.28.0", target .. ": Core first, current only")
    Check(groups[2].name == "YiboMail" and Versions(groups[2]) == "1.9.1-api1", target .. ": business addon current only")
    Check(core.db.releaseNotes.seen.YiboCore == "1.28.0" and core.db.releaseNotes.seen.YiboMail == "1.9.1-api1", target .. ": marked seen when shown")
    local popupText = TextsUnder(core.ReleaseNotesPopup.frame.content)
    Check(popupText:find("修复 1.28.0", 1, true) and popupText:find("修复", 1, true), target .. ": zh text rendered")
    Check(not popupText:find("1.27.0", 1, true), target .. ": older versions not shown on first use")
    local frame = core.ReleaseNotesPopup.frame
    Check(frame.width <= 460 and frame.height <= 420, target .. ": small fixed popup")
    frame.close.scripts.OnClick(frame.close)
    Check(not core.ReleaseNotesPopup:IsShown(), target .. ": close button hides")

    -- Upgrade: (seen, current], newly installed addon silent, combat deferral.
    local inCombat = true
    env, core, event, flush = Start(target, ExistingStore(target, { YiboCore = "1.26.0" }), Notes("1.28.0", "1.9.1-api1"),
        function(env) env.InCombatLockdown = function() return inCombat end end)
    flush()
    Check(not core.ReleaseNotesPopup:IsShown(), target .. ": deferred in combat")
    Check(core.db.releaseNotes.seen.YiboCore == "1.26.0" and core.db.releaseNotes.seen.YiboMail == nil, target .. ": nothing recorded while deferred")
    event("PLAYER_REGEN_ENABLED")
    Check(not core.ReleaseNotesPopup:IsShown(), target .. ": still pending while combat lockdown persists")
    inCombat = false
    event("PLAYER_REGEN_ENABLED")
    Check(core.ReleaseNotesPopup:IsShown(), target .. ": shown after leaving combat")
    groups = PopupGroups(core)
    Check(groups and #groups == 1 and Versions(groups[1]) == "1.28.0,1.27.0", target .. ": upgrade range")
    Check(core.db.releaseNotes.seen.YiboCore == "1.28.0" and core.db.releaseNotes.seen.YiboMail == "1.9.1-api1", target .. ": upgrade and new addon recorded")

    -- Same version and downgrade: no popup, downgrade recorded.
    env, core, event, flush = Start(target, ExistingStore(target, { YiboCore = "1.28.0", YiboMail = "2.0.0-api1" }), Notes("1.28.0", "1.9.1-api1"))
    flush()
    Check(not core.ReleaseNotesPopup:IsShown(), target .. ": same/downgrade silent")
    Check(core.db.releaseNotes.seen.YiboMail == "1.9.1-api1", target .. ": downgrade recorded")

    -- No data at all: no popup, no error; malformed global tolerated.
    env, core, event, flush = Start(target, ExistingStore(target), "garbage")
    flush()
    Check(not core.ReleaseNotesPopup:IsShown() and not core._private.ReleaseNotes.lastError, target .. ": malformed global ignored")

    -- English session with an English-less entry falls back to Chinese.
    local saved = ExistingStore(target)
    saved.settings = { language = "en" }
    local data = { YiboCore = { format = 1, target = target, current = "1.28.0", releases = {
        { version = "1.28.0", date = "2026-12-20", notice = Text("仅中文提示", nil),
          added = { Text("新增功能", "New feature") }, improved = { { zh = "只有中文" } } },
    } } }
    env, core, event, flush = Start(target, saved, data)
    flush()
    popupText = TextsUnder(core.ReleaseNotesPopup.frame.content)
    Check(popupText:find("New feature", 1, true) and not popupText:find("新增功能", 1, true), target .. ": English text")
    Check(popupText:find("只有中文", 1, true) and popupText:find("仅中文提示", 1, true), target .. ": falls back to zh")
    Check(popupText:find("Improved", 1, true) and popupText:find("Important", 1, true), target .. ": English labels")
    local Pick = core._private.ReleaseNotes.PickText
    Check(Pick({ zh = "中文" }) == "中文" and Pick({ en = "EN" }) == "EN", target .. ": either language suffices")
    core.Locale.language = "zh"
    Check(Pick({ en = "EN" }) == "EN", target .. ": zh session falls back to en")
    env.GetLocale = function() return "zhTW" end
    Check(Pick({ zh = "简", zhTW = "繁", en = "EN" }) == "繁" and Pick({ zh = "简" }) == "简", target .. ": optional zhTW")
    env.GetLocale = function() return "zhCN" end
    core.Locale.language = "en"
    Check(Pick({ zh = "简", zhTW = "繁", en = "EN" }) == "EN", target .. ": zhTW unused for English")

    -- 「更新说明」 page: help group, all data regardless of seen state.
    env, core, event, flush = Start(target, ExistingStore(target, { YiboCore = "1.28.0", YiboMail = "1.9.1-api1" }), Notes("1.28.0", "1.9.1-api1"))
    flush()
    Check(not core.ReleaseNotesPopup:IsShown(), target .. ": all seen, no popup")
    local view = core.AccountView
    view:ShowPage("release-notes"); flush()
    Check(view.activePageID == "release-notes", target .. ": page opens")
    local page = view.frame.instances["release-notes"]
    local pageText = TextsUnder(page.notes)
    Check(pageText:find("修复 1.26.0", 1, true) and pageText:find("修复 1.9.0-api1", 1, true), target .. ": page shows all bundled versions")
    Check(not pageText:find("9.9.9", 1, true), target .. ": page ignores other targets")
    Check(page.title.text == core:Text("RELEASE_NOTES.PAGE_TITLE"), target .. ": page title")
    local order, labels = {}, {}
    for _, button in ipairs(view.frame.navButtons) do
        if button.shown and button.pageID then order[#order + 1] = button.pageID end
    end
    local joined = table.concat(order, ",")
    Check(joined:find("help,release-notes,about", 1, true), target .. ": help group order " .. joined)

    -- Page without any data shows the empty state.
    env, core, event, flush = Start(target, ExistingStore(target), nil)
    flush()
    core.AccountView:ShowPage("release-notes"); flush()
    page = core.AccountView.frame.instances["release-notes"]
    Check(page.intro.text == core:Text("RELEASE_NOTES.EMPTY"), target .. ": empty state")
end

print("PASS release notes: " .. checks .. " checks")
