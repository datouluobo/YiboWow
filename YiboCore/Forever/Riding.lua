local Core = _G.YiboCore

Core._private.RegisterRidingDomain(function()
    local riding = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID and C_SkillInfo.GetSkillLineInfoByID(762)
    local rank = riding and riding.rank
    if type(rank) == "number" and rank >= 0 then return rank end
end, 150)
