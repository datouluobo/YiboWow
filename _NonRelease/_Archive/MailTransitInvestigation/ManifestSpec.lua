-- Manifests are discovered, not listed: YiboMail.toc is the missing-target hint (Common/TocHint.lua only);
-- each YiboMail_<Target>.toc loads that target's implementation. Since Mists 1.4.0 / Forever 0.2.0 the
-- legacy transfer migration is shared (Common/TransferMigration.lua) and its tracking boundary comes from
-- the target adapter (<Target>/Target.lua), so the adapter must load before the migration.
local manifests = {}
local listing = assert(io.popen('dir /b "YiboMail\\*.toc"'))
for name in listing:lines() do manifests[#manifests + 1] = name end
listing:close()
table.sort(manifests)
local targets = 0
for _, toc in ipairs(manifests) do
    local files, order, target = {}, {}, toc:match("^YiboMail_(.+)%.toc$")
    for line in io.lines("YiboMail/" .. toc) do
        local file = line:match("^%s*([^#%s].-)%s*$")
        if file then
            local key = file:gsub("\\", "/"):lower()
            assert(not files[key], "Duplicate load: " .. file); files[key] = true
            order[#order + 1] = key
            assert(loadfile("YiboMail/" .. file))
        end
    end
    local function Position(key) for index, value in ipairs(order) do if value == key then return index end end end
    local migration = Position("common/transfermigration.lua")
    if target then
        targets = targets + 1
        local adapter = Position(target:lower() .. "/target.lua")
        assert(migration and adapter and adapter < migration, "Target migration load boundary: " .. toc)
    else
        assert(toc == "YiboMail.toc" and #order == 1 and order[1] == "common/tochint.lua" and not migration,
            "Default manifest is the missing-target hint only: " .. toc)
    end
end
assert(targets > 0, "No target manifests found")
print(string.format("PASS: %d target manifests + hint; all loaded Lua syntax; no duplicate references; shared migration after each target adapter", targets))
