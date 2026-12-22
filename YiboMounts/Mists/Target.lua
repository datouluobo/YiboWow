local _, NS = ...

-- Loaded first by YiboMounts_Mists.toc. Declares the Mists target identity and
-- the few client primitives Common reads through NS.Target; Common never
-- checks product IDs or calls these client globals itself.
local Target = {
    id = "Mists",
    version = "1.1.0",
    -- Manifest Interface (must equal `## Interface` of YiboMounts_Mists.toc).
    -- The runtime gate is Target:IsClient(), not this number.
    interface = 50504,
    -- SavedVariables identity is unchanged by the multi-target layout.
    savedVariable = "YiboMountsDB",
    nativeSourceLines = true,
}
NS.Target = Target

function Target:GetCurrencyName(id)
    if C_CurrencyInfo and type(C_CurrencyInfo.GetCurrencyInfo) == "function" then
        local info = C_CurrencyInfo.GetCurrencyInfo(id)
        if type(info) == "table" and type(info.name) == "string" then return info.name end
    end
end

function Target:IsClient()
    return type(WOW_PROJECT_MISTS_CLASSIC) == "number" and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC
end

-- Client locale for the standalone (Core-less) language fallback.
function Target:GetClientLocale()
    return GetLocale and GetLocale() or "enUS"
end

-- Chat output usable before Core is ready.
function Target:Output(text)
    if DEFAULT_CHAT_FRAME and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage(text)
    end
end

-- Wrong-client protection: Bootstrap stops before EnsureDB and every hook
-- registration, and CollectionState stays silent, when this is false.
NS.CLIENT_SUPPORTED = Target:IsClient()
