-- Exercise the actual heatmap draw calls, including pooled delta labels.
local boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
local function luminance(rgb)
    local sum = 0.05
    for i, weight in ipairs({ 0.2126, 0.7152, 0.0722 }) do
        local x = rgb[i]
        sum = sum + weight * (x <= 0.04045 and x / 12.92 or ((x + 0.055) / 1.055)^2.4)
    end
    return sum
end
for _, target in ipairs({ 'Forever', 'Mists', 'Retail' }) do
    local env, core = boot(target)
    local theme = core.UITheme
    local c = theme.Colors
    local heat = theme:CreateChartHeatmap(env.UIParent, { width = 300 })
    local create = heat.frame.CreateTexture
    function heat.frame:CreateTexture(...)
        local region = create(self, ...)
        function region:SetColorTexture(...) self.fill = { ... } end
        return region
    end
    local minimum = math.huge
    for level, value in ipairs({ 1, 3, 7, 12, 18 }) do
        heat:SetData({ columns = { 'A' }, rows = { { label = 'X', values = { value }, deltas = { 1 } } } })
        local fill = heat.pools.texture.items[1].fill
        local bg = {}
        for i = 1, 3 do bg[i] = fill[i] * fill[4] + c.panel[i] * (1 - fill[4]) end
        local texts = heat.pools.text.items
        assert(texts[3]:GetText() == tostring(value) and texts[4]:GetText() == '+1')
        for index = 3, 4 do
            local ink = texts[index].textColor
            if target == 'Forever' then
                local ratio = luminance(ink) / luminance(bg)
                minimum = math.min(minimum, math.max(ratio, 1 / ratio))
            else
                assert(fill[4] == c.chart['ramp' .. level][4])
                local expected = index == 4 and c.chart.up or level >= 4 and c.bg or c.text
                for i = 1, 3 do assert(ink[i] == expected[i]) end
            end
        end
    end
    assert(minimum >= 4.5)
    print(target, target == 'Forever' and string.format('heat minimum %.2f:1', minimum) or 'original heat palette')
end
