-- Actual manifests and field formatting on each target.
local Boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
for _, target in ipairs({ 'Mists', 'Forever', 'Retail' }) do
    local env, core, event = Boot(target, nil, nil, function(e)
        e.UnitRace = function() return 'Human', 'Human', 1 end
        e.UnitSex = function() return 3 end
        e.CLASS_ICON_TCOORDS = { MAGE = { 0, 0.25, 0, 0.25 } }
        e.C_Texture = { GetAtlasInfo = function(name) if name == 'raceicon128-human-female' then return {} end end }
    end)
    event('ADDON_LOADED'); event('PLAYER_LOGIN'); event('PLAYER_ENTERING_WORLD', true, false)
    local fields = core.Fields:GetByConsumer('character-archive')
    assert(fields[1].id == 'character.identity' and fields[2].id == 'character.appearance', target .. ' field order')
    local field = fields[2]
    local character = core.Characters:GetCurrent()
    assert(character, target .. ' character')
    local data = character.domains.identity.data
    assert(data.raceFile == 'Human' and data.sex == 3, target .. ' identity data')
    character.class = 'MAGE'
    local text = core.Fields:FormatValue(character, field)
    assert(text:find('raceicon128-human-female', 1, true) and text:find('CHARACTERCREATE-CLASSES', 1, true), target .. ' icons')
    data.raceFile = nil
    text = core.Fields:FormatValue(character, field)
    assert(text:sub(1, 1) == '?', target .. ' old snapshot unknown')
    data.raceFile = 'NotARealRace'
    text = core.Fields:FormatValue(character, field)
    assert(text:sub(1, 1) == '?', target .. ' unsupported atlas unknown')
    assert(field.defaultVisible and field.defaultPreviewVisible, target .. ' visibility')
end
print('PASS archive identity icons: three targets')
