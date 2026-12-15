local Core = _G.YiboCore
local api = C_SpecializationInfo or {}
Core._private.RegisterSpecializationDomain(api.GetSpecialization or GetSpecialization,
    api.GetSpecializationInfo or GetSpecializationInfo)
