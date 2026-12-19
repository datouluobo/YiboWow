-- Offline check (run from repo root): the generated test data passes Core's own Collect/Decide for both targets.
local function Stub()
    _G.YiboCore = { _private = {}, Events = { Register = function() end }, AddonCatalog = {} }
    assert(loadfile("YiboCore/Runtime/ReleaseNotes.lua"))()
    return _G.YiboCore._private.ReleaseNotes
end
local RN = Stub()
local cases = {
    { target = "Mists", core = "1.28.0", hub = "1.1.0", prevCore = "1.27.0", prevHub = "1.0.0" },
    { target = "Forever", core = "0.18.0", hub = "1.1.0", prevCore = "0.17.0", prevHub = "1.0.0" },
}
for _, c in ipairs(cases) do
    _G.YiboReleaseNotes = nil
    assert(loadfile("_NonRelease/YiboReleaseNotesTest/YiboCore-" .. c.target .. ".lua"))()
    assert(loadfile("_NonRelease/YiboReleaseNotesTest/YiboTaskHub-" .. c.target .. ".lua"))()
    local entries = RN.Collect(_G.YiboReleaseNotes, c.target)
    assert(#entries == 2, c.target .. ": both addons accepted")
    local first = RN.Decide(entries, {}, false)
    assert(#first.show == 2, c.target .. ": first use shows both addons")
    for _, g in ipairs(first.show) do assert(#g.releases == 1, c.target .. ": first use = current version only") end
    local upgrade = RN.Decide(entries, { YiboCore = c.prevCore, YiboTaskHub = c.prevHub }, false)
    for _, g in ipairs(upgrade.show) do assert(#g.releases == 1 and g.releases[1].version == g.current, c.target .. ": upgrade shows newest only") end
    local two = RN.Decide(entries, { YiboCore = "0.1.0", YiboTaskHub = "0.7.0" }, false)
    for _, g in ipairs(two.show) do assert(#g.releases == 2, c.target .. ": older seen shows both versions") end
    assert(#RN.Decide(entries, {}, true).show == 0, c.target .. ": fresh install silent")
    assert(#RN.Decide(entries, { YiboCore = c.core, YiboTaskHub = c.hub }, false).show == 0, c.target .. ": already seen silent")
    -- Forever-only fixes must not leak into Mists.
    local hasForeverOnly = false
    for _, g in ipairs(first.show) do for _, item in ipairs(g.releases[1].fixed or {}) do
        if item.en:find("WoW Forever", 1, true) then hasForeverOnly = true end end end
    assert(hasForeverOnly == (c.target == "Forever"), c.target .. ": target-only items filtered")
    print(c.target .. ": ok")
end
