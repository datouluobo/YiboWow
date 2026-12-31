-- Repository root, Lua 5.1. For A/B supply BASELINE[path] from git show 5d7aa75:path.
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local function luminance(rgb)
    local function linear(v)
        return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * linear(rgb[1]) + 0.7152 * linear(rgb[2]) + 0.0722 * linear(rgb[3])
end
local function over(fg, bg)
    local rgb, alpha = {}, fg[4] or 1
    for i = 1, 3 do rgb[i] = fg[i] * alpha + bg[i] * (1 - alpha) end
    return rgb
end
local function contrast(fg, bg)
    return (luminance(over(fg, bg)) + 0.05) / (luminance(bg) + 0.05)
end
local function replay(target, sources)
    local original = loadfile
    if sources then
        loadfile = function(path)
            if sources[path] then return loadstring(sources[path], "@" .. path) end
            return original(path)
        end
    end
    local env, core, event, flush = Boot(target, nil, nil, function(client)
        client.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
        local methods = getmetatable(client.UIParent).__index
        function methods:SetColorTexture(...) self.tint = { ... } end
        function methods:SetBackdropColor(...) self.fill = { ... } end
        function methods:SetBackdropBorderColor(...) self.edge = { ... } end
        function methods:SetFont(face, size, flags) self.face, self.fontSize, self.flags = face, size, flags end
    end)
    loadfile = original
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); flush()
    local theme = core.UITheme
    local c, f, root = theme.Colors, theme.Font, env.UIParent
    local geometry, paint = {}, {}
    local function capture(name, region, color)
        local fields = { region:GetWidth(), region:GetHeight(), tostring(region.face), tostring(region.fontSize),
            tostring(region.flags), tostring(region:IsShown()), tostring(region:GetText()) }
        for _, point in ipairs(region.points) do
            for _, v in ipairs(point) do fields[#fields + 1] = type(v) == "table" and "region" or v end
        end
        geometry[name] = table.concat(fields, ":")
        paint[name] = table.concat(color, ",")
        return color
    end
    local title = theme:CreateText(root, f.title, c.text)
    local body = theme:CreateText(root, f.body, c.text)
    title:SetText("进度 Progress"); body:SetText("12 / 24")
    capture("title", title, title.textColor); capture("body", body, body.textColor)
    local h = theme:CreateMatrixHeader(root)
    h:SetWidth(128)
    theme:SetCharacterHeader(h, { name = "Mage", class = "MAGE", realm = "Realm" }, nil, { name = "Mage" })
    capture("class", h.label, h.label.textColor)
    assert(h.tooltipTitle and h.label.textColor[1] == 0.25)
    theme:SetMatrixHeader(h, "State", { color = c.warning, rule = c.accent })
    capture("state", h.label, h.label.textColor); capture("accent", h.rightRule, h.rightRule.tint)
    theme:SetMatrixHeader(h, "进度", { secondary = "Progress", height = theme.Table.characterHeaderHeight, color = c.muted })
    capture("surface", h, h.fill); capture("heading", h.label, h.label.textColor)
    capture("assist", h.secondary, h.secondary.textColor)
    capture("bottom", h.bottomRule, h.bottomRule.tint); capture("right", h.rightRule, h.rightRule.tint)
    local focus = theme:CreateCurrentCharacterOutline(h)
    capture("focus", focus, focus.edge)
    local separator = theme:CreateMenuSeparator(root)
    capture("separator", separator, separator.tint)
    local rows, stripes, grid = {}, {}, {}
    for i = 1, 2 do
        local row = env.CreateFrame("Frame", nil, root, "BackdropTemplate")
        row:SetSize(256, theme.Table.rowHeight); row:SetBackdropColor(unpack(theme:GetDataRowColor(i)))
        local edges = theme:CreatePixelBorder(row, { color = c.matrixLine }).edges
        grid[i] = capture("grid" .. i, edges.bottom, edges.bottom.tint)
        theme:ApplyDataColumnTints(row, { 128, 128 })
        assert(not row.columnTints[1]:IsShown() and row.columnTints[2]:IsShown())
        rows[i] = over(capture("row" .. i, row, row.fill), c.bg)
        stripes[i] = over(capture("stripe" .. i, row.columnTints[2], row.columnTints[2].tint), rows[i])
        assert(contrast(body.textColor, stripes[i]) >= 4.5)
    end
    local metrics = { grid = contrast(grid[1], rows[1]), separator = contrast(separator.tint, c.panel),
        headerRule = contrast(h.rightRule.tint, h.fill), title = luminance(title.textColor), body = luminance(body.textColor),
        heading = luminance(h.label.textColor), assist = luminance(h.secondary.textColor) }
    if target == "Forever" and not sources then
        assert(metrics.title > metrics.body and metrics.body > metrics.heading and metrics.heading > metrics.assist)
        assert(contrast(h.secondary.textColor, h.fill) >= 4.5 and contrast(focus.edge, h.fill) >= 3)
        assert(luminance(rows[1]) < luminance(stripes[1]) and luminance(stripes[1]) < luminance(rows[2])
            and luminance(rows[2]) < luminance(stripes[2]))
        assert(h.bottomRule.tint[4] < c.lineSoft[4] and separator.tint[4] < c.lineSoft[4])
    end
    return geometry, paint, metrics
end
for _, target in ipairs({ "Forever", "Mists", "Retail" }) do
    local geo, paint, now = replay(target)
    if BASELINE then
        assert(BASELINE["YiboCore/UI/Theme.lua"])
        local oldGeo, oldPaint, old = replay(target, BASELINE)
        local changes = { title=true, heading=true, right=true, bottom=true, separator=true,
            grid1=true, grid2=true, stripe1=true, stripe2=true }
        local count, changed = 0, 0
        for name, value in pairs(geo) do
            count = count + 1
            assert(value == oldGeo[name], target .. " geometry: " .. name)
            local different = paint[name] ~= oldPaint[name]
            assert(different == (target == "Forever" and changes[name] == true), target .. " paint: " .. name)
            if different then changed = changed + 1 end
        end
        if target == "Forever" then
            for _, key in ipairs({ "grid", "separator", "headerRule", "title", "body", "heading", "assist" }) do
                print(string.format("%s %.4f -> %.4f", key, old[key], now[key]))
            end
            assert(now.grid < old.grid and now.separator < old.separator and now.headerRule < old.headerRule)
        end
        print(target, "geometry matched", count, "paint changes", changed)
    end
    print(target, "matrix styles OK")
end
