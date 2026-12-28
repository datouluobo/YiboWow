local A = _G.YiboMail
local G = {}; A.GoldRules = G
-- Storage precision, NOT a client or mail limit. Leave room for Lua 5.1's
-- 14 significant digit decimal round trip. Never add fee to an amount.
local MAX = 99999999999999
local function Copper(n)
    return type(n) == "number" and n >= 0 and n <= MAX and n == math.floor(n)
end
function G:Parse(text)
    if type(text) == "string" and #text <= 14 and text:match("^%d+$") then return tonumber(text) end
end
function G:ParseCoins(gold, silver, copper)
    if gold == "" and silver == "" and copper == "" then return end
    local g = self:Parse(gold == "" and "0" or gold)
    local s = self:Parse(silver == "" and "0" or silver)
    local c = self:Parse(copper == "" and "0" or copper)
    if g and g <= math.floor(MAX / 10000) and s and s <= 99 and c and c <= 99 then
        return g * 10000 + s * 100 + c
    end
end
function G:Coins(value)
    return string.format("%.0f", math.floor(value / 10000)), tostring(math.floor(value / 100) % 100), tostring(value % 100)
end
local function ValidAmount(mode, value)
    return Copper(value) and (mode == "reserve" or mode == "fixed" and value > 0)
end
function G:Calculate(mode, value, balance, postage, limit)
    if not ValidAmount(mode, value) then return nil, "amount" end
    if not Copper(balance) then return nil, "balance" end
    if not Copper(postage) then return nil, "postage" end
    if not Copper(limit) or limit == 0 then return nil, "limit" end
    local available = balance - postage
    if available < value then return nil, "funds" end
    local amount = mode == "fixed" and value or available - value
    if amount == 0 then return nil, "surplus" end
    if amount > limit then return nil, "over" end
    return { amount = amount, remaining = available - amount, balance = balance, postage = postage, limit = limit }
end

-- Count collisions before filtering, including legacy aliases. Never resolve
-- a missing member by contact, display label or an address typed by the user.
function G:Roster(records)
    local ids, keys, candidates, list, byID = {}, {}, {}, {}, {}
    local R, excluded = A.Recipients, {}
    for _, c in ipairs(records or A.Core.Characters:GetAllCached({ identityOnly = true }) or {}) do
        local id = c.id
        if id then ids[id] = (ids[id] or 0) + 1 end
        local address = R:CharacterAddress(c)
        local key = R:Key(address)
        if key ~= "" then keys[key] = (keys[key] or 0) + 1 end
        if type(id) == "string" and id:match("^%S+$") and not id:match("^legacy:") and key ~= ""
            and type(c.name) == "string" and not c.name:find("-")
            and (R.hasRealms and type(c.realm) == "string" and R:Key(c.realm) ~= ""
                or not R.hasRealms and c.name:match("^%S+ %S+$")) then
            local label = A.Core.Characters:FormatName(c, { nameMode = "original", realmMode = "full" })
            if label and label ~= "" then
                candidates[#candidates + 1] = { id = id, key = key, address = address, label = label, character = c }
            else
                excluded[id] = "missingLabel"
            end
        elseif id then
            excluded[id] = R.hasRealms and "addressFormat" or "doubleFormat"
        end
    end
    for _, c in ipairs(candidates) do
        if ids[c.id] == 1 and keys[c.key] == 1 then
            list[#list + 1] = c; byID[c.id] = c
        else
            excluded[c.id] = "duplicateAddress"
        end
    end
    for id, count in pairs(ids) do if count > 1 then excluded[id] = "duplicateID" end end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list, byID, excluded
end
function G:ReviewRoster()
    local ok, records = pcall(A.Core.Characters.GetAll, A.Core.Characters, { identityOnly = true })
    if not ok or type(records) ~= "table" then return { byID = {}, unavailable = true } end
    local _, byID, excluded = self:Roster(records)
    return { byID = byID, excluded = excluded }
end
local fields = { id = true, senderID = true, recipientID = true, mode = true, copper = true }
local function GoldOnly(rule)
    if type(rule) ~= "table" then return false end
    for key in pairs(rule) do if not fields[key] then return false end end
    return true
end
local function Resolve(rule, byID)
    if not GoldOnly(rule) then return nil, "store" end
    if not byID then byID = select(2, G:Roster()) end
    local sender, recipient = byID[rule.senderID], byID[rule.recipientID]
    if not sender or not recipient or sender == recipient then return nil, "identity" end
    if not ValidAmount(rule.mode, rule.copper) then return nil, "amount" end
    return sender, recipient
end
local function Store()
    local store = A.db.goldRules
    if store == nil then return { version = 1, revision = 0, entries = {} } end
    if type(store) == "table" and store.version == 1 and Copper(store.revision) and store.revision < MAX
        and (store.lastNumber == nil or Copper(store.lastNumber)) and type(store.entries) == "table" then return store end
end
function G:List()
    local store, list = Store(), {}
    if not store then return list, "store" end
    local last = store.lastNumber or 0
    for id, rule in pairs(store.entries) do
        if type(id) ~= "string" or not id:match("^g%d+$") or not GoldOnly(rule) or rule.id ~= id
            or type(rule.senderID) ~= "string" or type(rule.recipientID) ~= "string"
            or not ValidAmount(rule.mode, rule.copper) then return {}, "store" end
        local number = self:Parse(id:sub(2))
        if not number then return {}, "store" end
        last = math.max(last, number)
        list[#list + 1] = A.Copy(rule)
    end
    table.sort(list, function(a, b)
        local x, y = tonumber(a.id:sub(2)), tonumber(b.id:sub(2))
        return x < y or x == y and a.id < b.id
    end)
    return list, nil, store.revision, last
end
function G:Save(rule, revision)
    local _, err, current, last = self:List()
    if err or revision ~= current then return nil, "store" end
    local sender, recipient = Resolve(rule)
    if not sender then return nil, recipient end
    local store = Store()
    if not rule.id and last >= MAX then return nil, "store" end
    local id = rule.id or ("g" .. (last + 1))
    if (rule.id and not store.entries[id]) or (not rule.id and store.entries[id]) then return nil, "store" end
    store.lastNumber = rule.id and last or last + 1
    store.entries[id] = { id = id, mode = rule.mode, copper = rule.copper, senderID = sender.id, recipientID = recipient.id }
    store.revision = current + 1; A.db.goldRules = store
    return id
end
function G:Delete(id, revision)
    local _, err, current, last = self:List()
    if err or current ~= revision or not Store().entries[id] then return nil, "store" end
    local store = Store(); store.lastNumber = last
    store.entries[id] = nil; store.revision = current + 1
    return true
end

function G:Preview(rule, facts, byID)
    local sender, recipient = Resolve(rule, byID)
    if not sender then return nil, recipient end
    local current = A.Recipients:Current()
    if not current or current.id ~= sender.id or A.Core.Characters:GetCurrentID() ~= sender.id
        or A.Recipients:CharacterAddress(current) ~= sender.address or current.faction ~= sender.character.faction then return nil, "current" end
    if A.db.sendBlacklist.senders[current.id] then return nil, "blocked" end
    local allowed, reason = A.Recipients:CanRuleSend(recipient.address, current)
    if not allowed then return nil, "route", reason end
    local quote, err = self:Calculate(rule.mode, rule.copper, facts.balance, facts.postage, facts.limit)
    if not quote then return nil, err end
    quote.senderID, quote.recipientID = sender.id, recipient.id
    quote.sender, quote.recipient, quote.faction = sender.address, recipient.address, current.faction
    quote.mode, quote.copper = rule.mode, rule.copper
    return quote
end
-- Settings may be open away from a mailbox. Price only in the target's clean send pane.
function G:ReadPreview(rule, byID)
    if not GoldOnly(rule) then return nil, "store" end
    if not rule.senderID or rule.senderID ~= A.Core.Characters:GetCurrentID() then
        return self:Preview(rule, {}, byID)
    end
    local ok, balance = pcall(GetMoney)
    local facts = { balance = ok and Copper(balance) and balance or nil }
    local quote, err, reason = self:Preview(rule, facts, byID)
    if err == "current" or err == "identity" then return nil, err end
    return quote, err, reason, facts.balance
end

-- Offline protocol only. The reader supplies a complete simulated observation;
-- there is deliberately no transport, draft writer, event hook or enable flag.
local function Observe(id, read)
    local facts = read()
    local rules, err, revision = G:List()
    if err then return nil, err end
    local rule
    for _, entry in ipairs(rules) do if entry.id == id then rule = entry end end
    if not rule or type(facts) ~= "table" or facts.mailbox ~= true or facts.idle ~= true
        or facts.verified ~= true or not Copper(facts.session) then return nil, "unavailable" end
    local q, why = G:Preview(rule, facts)
    if not q then return nil, why end
    local d = facts.draft
    if type(d) ~= "table" or d.recipient ~= q.recipient or d.money ~= q.amount or d.cod ~= 0
        or d.codMode ~= false or d.items ~= 0 or d.currencies ~= 0 or not Copper(d.revision)
        or type(d.subject) ~= "string" or type(d.body) ~= "string" then return nil, "draft" end
    q.id, q.revision, q.session, q.draftRevision = id, revision, facts.session, d.revision
    q.subject, q.body = d.subject, d.body
    return q
end
-- One simulated lane per module lifetime, including after an unknown result.
local lane
function G:OfflineReview(read)
    if lane then return lane end
    assert(type(read) == "function")
    local state, pending, token, attempt = "idle"
    local function Sample(id)
        local ok, q, reason = pcall(Observe, id, read)
        if not ok then return nil, "unavailable" end
        return q, reason
    end
    local review = {}
    function review:Begin(id)
        if state ~= "idle" then return nil, state end
        state = "checking"
        local q, err = Sample(id)
        if state ~= "checking" then return nil, state end
        if not q then state = "idle"; return nil, err end
        pending, token, state = q, {}, "confirm"
        return A.Copy(q), token
    end
    function review:Confirm(ticket, accepted)
        if state ~= "confirm" or ticket ~= token then return nil, state end
        token, state = nil, "checking"
        if accepted ~= true then state = "cancelled"; return nil, state end
        local q, err = Sample(pending.id)
        if state ~= "checking" then return nil, state end
        for key, value in pairs(pending) do
            if not q or q[key] ~= value then state = "changed"; return nil, err or state end
        end
        state, attempt = "attempted", ticket
        return true
    end
    function review:Stop()
        if state == "attempted" then state = "unknown"
        elseif state == "checking" or state == "confirm" then state = "cancelled" end
    end
    function review:Result(ticket, result)
        if state == "attempted" then
            state = ticket ~= attempt and "unknown"
                or result == "success" and "clientSuccess" or result == "failed" and "failed" or "unknown"
        end
        return state
    end
    function review:State() return state end
    lane = review
    return review
end
