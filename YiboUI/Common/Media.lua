-- Registers Yibo media into LibSharedMedia-3.0 (embedded in Libs/). Runs at
-- file load, before any saved data is touched; LSM ignores a second
-- registration of the same key, so /reload never duplicates entries.
-- Registration is gated on the client identity only: it writes no saved data,
-- so other addons' dropdowns list the media even when YiboCore is outdated.
local Addon = _G.YiboUI
local Media = {}
Addon.Media = Media

local ROOT = "Interface\\AddOns\\YiboUI\\Media\\"
Media.FILES = {
    { "statusbar", "statusbar", ROOT .. "YiboBarGloss.tga" },
    { "statusbarFlat", "statusbar", ROOT .. "YiboBarFlat.tga" },
    { "statusbarGradient", "statusbar", ROOT .. "YiboBarGradient.tga" },
    { "border", "border", ROOT .. "YiboBorder1px.tga" },
    { "numberFont", "font", ROOT .. "Fonts\\BarlowSemiCondensed-SemiBold.ttf" },
}

-- Barlow covers Latin only, but its digits render on every client, so it is
-- flagged for all locales (LSM otherwise drops unflagged fonts on non-western
-- clients). Only number texts may use it.
local ALL_LOCALES = 1 + 2 + 4 + 8 + 128

function Media:Register()
    if not Addon.Target:MatchesClient() then return false end
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not LSM then return false end
    for _, entry in ipairs(self.FILES) do
        local tokenKey, mediaType, path = entry[1], entry[2], entry[3]
        local name = Addon.Style.media[tokenKey]
        if not LSM:IsValid(mediaType, name) then
            LSM:Register(mediaType, name, path, mediaType == "font" and ALL_LOCALES or nil)
        end
    end
    self.LSM = LSM
    return true
end

-- LSM name of the body text font. YiboUI ships no CJK font yet (Docs/05):
-- Chinese clients use the client's own sans face ("聊天" = Fonts\ARHei.ttf,
-- registered by LSM for zhCN/zhTW), every other client LSM's default font.
function Media:TextFontName()
    local LSM = self.LSM
    if not LSM then return "Friz Quadrata TT" end
    if LSM:IsValid("font", "聊天") then return "聊天" end
    return LSM:GetDefault("font") or "Friz Quadrata TT"
end

-- Path of a registered Yibo medium (nil when LSM is missing).
function Media:Fetch(tokenKey)
    local entry
    for _, item in ipairs(self.FILES) do if item[1] == tokenKey then entry = item end end
    if not entry then return nil end
    return entry[3]
end

-- Deep-skin textures used directly by overlays (not shared through LSM):
-- the accent dot, the check mark, the statistic-bar alpha gradient mask
-- (Docs/03 80% -> 53%) and a 9-slice rounded-rectangle mask. A texture takes
-- at most 3 masks on this client, so the bar fill carries exactly two
-- (rounded + gradient) and the track one.
Media.TEXTURES = {
    dot = ROOT .. "YiboDot.tga",
    check = ROOT .. "YiboCheck.tga",
    gradient = ROOT .. "YiboMaskGradient.tga",
    -- 9-slice rounded rectangle (margins = Style.deep.barRadius).
    rounded = ROOT .. "YiboMaskRounded.tga",
}

Media:Register()
