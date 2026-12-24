local _, Addon = ...

-- Appearance state model (shared by every target). States are stable ASCII
-- IDs; labels come from Locales under STATE.<id>.
local Model = {}
Addon.Model = Model

Model.STATE = {
    UNCOLLECTED = "uncollected",                   -- appearance not owned by the account
    SAME_APPEARANCE = "sameAppearanceOwned",       -- another source of this appearance is owned
    SOURCE_OWNED = "sourceOwned",                  -- this exact source is permanently owned
    TEMPORARY = "temporary",                       -- source owned only conditionally (trade/refund window)
    NO_APPEARANCE = "noAppearance",                -- item has no collectable appearance
    NOT_COLLECTABLE = "notCollectable",            -- target rule: this character cannot collect it
    UNKNOWN = "unknown",                           -- unreadable / item not cached / index not ready
}

Model.LABEL_KEY = {
    uncollected = "STATE.UNCOLLECTED",
    sameAppearanceOwned = "STATE.SAME_APPEARANCE",
    sourceOwned = "STATE.SOURCE_OWNED",
    temporary = "STATE.TEMPORARY",
    noAppearance = "STATE.NO_APPEARANCE",
    notCollectable = "STATE.NOT_COLLECTABLE",
    unknown = "STATE.UNKNOWN",
}

-- Visual (appearance-level, account-wide) states kept by Index.
Model.VISUAL = { OWNED = "owned", TEMPORARY = "temporary", NONE = "none", UNKNOWN = "unknown" }

-- Source-level states returned by the target adapter.
Model.SOURCE = { PERMANENT = "permanent", CONDITIONAL = "conditional", NONE = "none" }

-- facts = {
--   hasAppearance = true | false | nil,   -- false: the item has no appearance
--   source = "permanent" | "conditional" | "none" | nil,
--   visual = "owned" | "temporary" | "none" | "unknown" | nil,
-- }
-- Unreadable facts resolve to unknown; they are never treated as uncollected.
function Model:Resolve(facts)
    if type(facts) ~= "table" then return self.STATE.UNKNOWN end
    if facts.hasAppearance == false then return self.STATE.NO_APPEARANCE end
    if facts.hasAppearance ~= true then return self.STATE.UNKNOWN end
    if facts.source == self.SOURCE.PERMANENT then return self.STATE.SOURCE_OWNED end
    if facts.source == self.SOURCE.CONDITIONAL then return self.STATE.TEMPORARY end
    if facts.source ~= self.SOURCE.NONE then return self.STATE.UNKNOWN end
    if facts.visual == self.VISUAL.OWNED then return self.STATE.SAME_APPEARANCE end
    if facts.visual == self.VISUAL.NONE or facts.visual == self.VISUAL.TEMPORARY then
        return self.STATE.UNCOLLECTED
    end
    return self.STATE.UNKNOWN
end

-- Only permanently owned appearances count toward totals and growth.
function Model:IsCounted(visualState) return visualState == self.VISUAL.OWNED end

function Model:IsValidState(state)
    return type(state) == "string" and self.LABEL_KEY[state] ~= nil
end

function Model:GetLabelKey(state) return self.LABEL_KEY[state] or self.LABEL_KEY.unknown end
