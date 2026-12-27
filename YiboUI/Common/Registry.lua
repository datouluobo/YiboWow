-- Adapter registry (Docs/04-适配器规范.md): detection, apply/revert dispatch,
-- touched-key backup and combat deferral. Adapters never write saved data of
-- their own; every backup lives in YiboUIForeverDB.backup / .written.
local Addon = _G.YiboUI
local Registry = { adapters = {}, order = {}, queue = {}, reload = {} }
Addon.Registry = Registry

local DETECT = { ok = true, outdated = true, absent = true, unloaded = true, disabled = true, shared = true }
-- overlay (Docs/04): runtime textures on the host's frames, post-hooks only,
-- nothing saved except the applied flag; re-attached on every login.
local METHODS = { skin = true, config = true, overlay = true }

local function Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = Copy(item) end
    return copy
end
Registry.Copy = Copy

local function Same(left, right)
    if type(left) ~= "table" or type(right) ~= "table" then return left == right end
    for key, item in pairs(left) do if not Same(item, right[key]) then return false end end
    for key in pairs(right) do if left[key] == nil then return false end end
    return true
end
Registry.Same = Same

-- Idempotent: a second registration of the same id returns the first one.
function Registry:Register(adapter)
    assert(type(adapter) == "table" and type(adapter.id) == "string", "adapter id required")
    if self.adapters[adapter.id] then return self.adapters[adapter.id] end
    assert(METHODS[adapter.method], "unsupported adapter method")
    for _, name in ipairs({ "Detect", "Apply", "Revert", "Touches" }) do
        assert(type(adapter[name]) == "function", "adapter " .. adapter.id .. " lacks " .. name)
    end
    self.adapters[adapter.id] = adapter
    self.order[#self.order + 1] = adapter
    table.sort(self.order, function(left, right)
        if left.addon ~= right.addon then return left.addon < right.addon end
        return left.id < right.id
    end)
    return adapter
end

function Registry:List() return self.order end
function Registry:Get(id) return self.adapters[id] end

-- Never raises: a detection error counts as an unverified version.
function Registry:Detect(adapter)
    local ok, result = pcall(adapter.Detect, adapter)
    if ok and DETECT[result] then return result end
    return "outdated"
end

-- absent / outdated / queued / reload / applied / ready
function Registry:GetStatus(id)
    local adapter = self.adapters[id]
    if not adapter then return "absent" end
    local detected = self:Detect(adapter)
    if detected == "disabled" and Addon.db.applied[id] then return "inactive" end
    if detected ~= "ok" then return detected end
    if self.queue[id] then return "queued" end
    if self.reload[id] then return "reload" end
    if not Addon.db.applied[id] then return "ready" end
    -- Applied to data the player has switched away from (EllesmereUI profile):
    -- the look is not on screen; revert still writes back where it was applied.
    if type(adapter.AppliedHere) == "function" then
        local ok, here = pcall(adapter.AppliedHere, adapter, Addon.db.backup[id] or {})
        if ok and here == false then return "elsewhere" end
    end
    -- The host addon was updated after applying: the look may no longer match
    -- what this version of the adapter writes. Offer a re-apply instead of
    -- staying silent (structure checks in Detect still guard every write).
    local recorded = Addon.db.hostVersion and Addon.db.hostVersion[id]
    if recorded and recorded ~= (Addon.GetAddOnVersion(adapter.addon) or "") then return "updated" end
    return "applied"
end

local function InCombat() return InCombatLockdown and InCombatLockdown() end

function Registry:EnsureCombatFrame()
    if self.combatFrame then return end
    self.combatFrame = CreateFrame("Frame")
    self.combatFrame:SetScript("OnEvent", function() Registry:FlushQueue() end)
end

-- op = "apply" | "revert". Returns the outcome ("done", "reload", "queued",
-- "skipped") or nil + error text. Only runs on player request.
function Registry:Request(id, op)
    if not self.adapters[id] then return nil, "unknown adapter" end
    if InCombat() then
        self.queue[id] = op
        self:EnsureCombatFrame()
        self.combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return "queued"
    end
    return self:Run(id, op)
end

function Registry:FlushQueue()
    if InCombat() then return end
    if self.combatFrame then self.combatFrame:UnregisterEvent("PLAYER_REGEN_ENABLED") end
    local pending = self.queue
    self.queue = {}
    local outcomes = {}
    for _, adapter in ipairs(self.order) do
        local op = pending[adapter.id]
        if op then outcomes[#outcomes + 1] = { id = adapter.id, op = op, self:Run(adapter.id, op) } end
    end
    if self.OnQueueFlushed then self.OnQueueFlushed(outcomes) end
    return outcomes
end

function Registry:Run(id, op)
    local adapter, db = self.adapters[id], Addon.db
    local status = self:Detect(adapter)
    if status ~= "ok" and not (status == "disabled" and op == "revert") then return nil, "unavailable" end
    if op == "apply" then
        if db.applied[id] then return "skipped" end
        -- Stored before writing: a failure halfway still leaves a revertible record.
        -- Overlays keep their originals in memory and persist only the flag.
        db.applied[id] = true
        if adapter.method ~= "overlay" then db.backup[id], db.written[id] = {}, {} end
        local ok, result = pcall(adapter.Apply, adapter, Addon.Style, db.backup[id] or {}, db.written[id] or {})
        if not ok then
            -- Roll back whatever was written before the error.
            pcall(adapter.Revert, adapter, db.backup[id] or {}, db.written[id] or {})
            db.backup[id], db.written[id], db.applied[id] = nil, nil, nil
            return nil, tostring(result)
        end
        if result == "reload" then self.reload[id] = true end
        db.revision = db.revision or {}
        db.revision[id] = adapter.revision or 1
        db.hostVersion = db.hostVersion or {}
        db.hostVersion[id] = Addon.GetAddOnVersion(adapter.addon) or ""
        return result or "done"
    elseif op == "revert" then
        if not db.applied[id] then return "skipped" end
        local ok, result, kept = pcall(adapter.Revert, adapter, db.backup[id] or {}, db.written[id] or {})
        if not ok then return nil, tostring(result) end
        db.backup[id], db.written[id], db.applied[id] = nil, nil, nil
        if db.revision then db.revision[id] = nil end
        if db.hostVersion then db.hostVersion[id] = nil end
        self.reload[id] = result == "reload" or nil
        return result or "done", kept
    elseif op == "reapply" then
        -- Jade surfaces are independent of the backdrop. Update in place on
        -- host updates; a revert/apply cycle would overwrite manual edits.
        if adapter.fixedStyle and db.applied[id] then
            if self:GetStatus(id) ~= "updated" then return "skipped" end
            local ok, result = pcall(adapter.UpdateJade, adapter, db.backup[id], db.written[id],
                (db.revision[id] or 1) < adapter.revision)
            if not ok then return nil, tostring(result) end
            db.revision[id] = adapter.revision
            self.reload[id] = result == "reload" or nil
            db.hostVersion[id] = Addon.GetAddOnVersion(adapter.addon) or ""
            return result
        end
        local reverted, err = self:Run(id, "revert")
        if reverted == nil then return nil, err end
        return self:Run(id, "apply")
    end
    return nil, "unknown operation"
end

-- An adapter applied by an older YiboUI that writes fewer keys than the
-- current one (lower revision) is re-applied once, so new targets take effect
-- without the player reverting by hand. Skipped in combat (next login).
function Registry:UpgradeApplied(jadeOnly)
    if InCombat() then return {} end
    local db, outcomes = Addon.db, {}
    db.revision = db.revision or {}
    for _, adapter in ipairs(self.order) do
        local id = adapter.id
        -- Not while it is applied to another EUI profile: re-applying would move
        -- the look onto the profile the player switched to without being asked.
        local upgrade = (db.revision[id] or 1) < (adapter.revision or 1)
        if adapter.UpdateJade and db.applied[id] then
            local written = db.written[id]
            if (upgrade or jadeOnly or (written and written.level ~= Addon.Style.jadeLevel))
                and self:GetStatus(id) == "applied" then
                local ok, result = pcall(adapter.UpdateJade, adapter, db.backup[id], written, upgrade)
                if ok then
                    db.revision[id] = adapter.revision
                    self.reload[id] = result == "reload" or nil
                end
                outcomes[#outcomes + 1] = { id = id, op = "apply", ok and result or nil, not ok and result or nil }
            end
        elseif not jadeOnly and upgrade
            and (self:GetStatus(id) == "applied" or self:GetStatus(id) == "updated") then
            self:Run(id, "revert")
            outcomes[#outcomes + 1] = { id = id, op = "apply", self:Run(id, "apply") }
        end
    end
    return outcomes
end

-- Installs applied before host versions were recorded (0.1.2 and earlier):
-- take the version seen at this login as the baseline.
function Registry:RecordHostVersions()
    local db = Addon.db
    db.hostVersion = db.hostVersion or {}
    for _, adapter in ipairs(self.order) do
        if db.applied[adapter.id] and db.hostVersion[adapter.id] == nil and self:Detect(adapter) == "ok" then
            db.hostVersion[adapter.id] = Addon.GetAddOnVersion(adapter.addon) or ""
        end
    end
end

-- Re-applies every applied adapter after a style change (revert, then apply
-- with the new values). Refused in combat. Returns outcomes like FlushQueue.
function Registry:Reapply()
    if InCombat() then return nil, "combat" end
    local outcomes = {}
    for _, adapter in ipairs(self.order) do
        local status = self:GetStatus(adapter.id)
        if not adapter.fixedStyle and (status == "applied" or status == "updated") then
            self:Run(adapter.id, "revert")
            outcomes[#outcomes + 1] = { id = adapter.id, op = "apply", self:Run(adapter.id, "apply") }
        end
    end
    return outcomes
end

-- Overlays live only at runtime: every applied one attaches again after
-- login (Docs/04 "时机"). Never writes saved data.
function Registry:Reattach()
    local attached = 0
    for _, adapter in ipairs(self.order) do
        if adapter.method == "overlay" and Addon.db.applied[adapter.id] and self:Detect(adapter) == "ok" then
            if pcall(adapter.Apply, adapter, Addon.Style, {}, {}) then attached = attached + 1 end
        end
    end
    return attached
end

-- Wraps an overlay hook. Hooks run inside the host's own refresh, so an
-- error must never reach the host: the first one pauses the overlay until
-- the next apply or reload and is reported once.
function Registry:Guard(adapter, fn)
    return function(...)
        if not adapter.active or adapter.paused then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            adapter.paused = tostring(err)
            Addon:Print(Addon:T("RESULT.OVERLAY_ERROR", Addon:T(adapter.nameKey), adapter.paused))
        end
    end
end

---------------------------------------------------------------------------
-- Config helpers: a target is { path = { key, ... }, value = v } below the
-- adapter's root table. Only listed keys are read or written.
---------------------------------------------------------------------------
local function GetPath(root, path)
    local node = root
    for index = 1, #path do
        if type(node) ~= "table" then return nil end
        node = node[path[index]]
    end
    return node
end
Registry.GetPath = GetPath

local function SetPath(root, path, value)
    local node = root
    for index = 1, #path - 1 do
        node = node[path[index]]
        if type(node) ~= "table" then return false end
    end
    node[path[#path]] = value
    return true
end

function Registry.ApplyTargets(root, targets, backup, written)
    for index, target in ipairs(targets) do
        backup[index] = { path = Copy(target.path), value = Copy(GetPath(root, target.path)) }
        written[index] = { value = Copy(target.value) }
    end
    for _, target in ipairs(targets) do SetPath(root, target.path, Copy(target.value)) end
end

-- Restores keys whose value still equals what was written; a key the
-- player changed after applying keeps the player's value. Returns kept count.
function Registry.RevertTargets(root, backup, written)
    local kept = 0
    for index, entry in ipairs(backup) do
        local record = written[index]
        if record and Same(GetPath(root, entry.path), record.value) then
            SetPath(root, entry.path, Copy(entry.value))
        else
            kept = kept + 1
        end
    end
    return kept
end
