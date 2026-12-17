local ADDON_NAME, NS = ...

-- Shared namespace. The target manifest loads its Target.lua first; this file
-- reads only NS.Target (version, interface, savedVariable, GetClientLocale)
-- and never checks product IDs or calls client APIs itself.
local Target = assert(NS.Target, "YiboMounts target identity must load before Common/Namespace.lua")

NS.NAME = ADDON_NAME
NS.VERSION = Target.version
NS.INTERFACE = Target.interface
NS.Locale = NS.Locale or {}
NS.DefaultSettings = {
    collectionStatus = {
        showName = true,
        showSource = true,
        showCost = true,
        showCollected = true,
        showUncollected = true,
    },
}

local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            target[key] = type(target[key]) == "table" and target[key] or {}
            ApplyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

function NS:EnsureDB()
    local name = self.Target.savedVariable
    local db = _G[name] or {}
    _G[name] = db
    ApplyDefaults(db, { version = 1, settings = self.DefaultSettings })
    db.version = math.max(tonumber(db.version) or 0, 1)
    return db
end

function NS:GetSettings()
    return self:EnsureDB().settings
end

function NS:GetLocaleTable()
    if self.CoreIntegration and self.CoreIntegration.localeAvailable and _G.YiboCore
        and _G.YiboCore.Locale and _G.YiboCore.Locale.GetLanguage then
        return _G.YiboCore.Locale:GetLanguage() == "zh" and self.Locale.zhCN or self.Locale.enUS or {}
    end
    local locale = self.Target:GetClientLocale()
    if locale == "zhTW" then locale = "zhCN" end
    return self.Locale[locale] or self.Locale.enUS or {}
end

function NS:L(key)
    if self.CoreIntegration and self.CoreIntegration.localeAvailable then
        return _G.YiboCore.Locale:Get(self.NAME, key)
    end
    local active = self:GetLocaleTable()
    return active[key] or (self.Locale.enUS and self.Locale.enUS[key]) or key
end

function NS:GetLocalizedText(values)
    if type(values) ~= "table" then return nil end
    local language = self:GetLocaleTable() == self.Locale.zhCN and "zhCN" or "enUS"
    return values[language] or values.enUS or values.zhCN
end

function NS:SafeCall(callback, ...)
    local ok, result = pcall(callback, ...)
    if ok then return result end
    return nil
end
