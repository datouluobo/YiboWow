local _, Addon = ...
-- 配点 / 奖励 / 悬停 surfaces. Tables reuse Addon.Grid; the reward track is the
-- only local drawing (Core has no progress-track control).
local Panels = {}
Addon.Panels = Panels
local function T(...) return Addon.Text(...) end
local Cell = function(...) return Addon.View.Cell(...) end
local treeOrder = { "progression", "professions", "adventure" }
-- Track height without a caption: bar plus threshold labels.
Panels.TRACK_HEIGHT = 30
-- Main-page track with milestone item icons above the bar.
Panels.RICH_TRACK_HEIGHT = 58
local MILESTONE_ICON = 26
-- One spent trait node in a 配点 cell: icon, name and rank pips.
Panels.NODE_HEIGHT = 30

-- Account reward track 0..total with threshold ticks. With `rich` set (main
-- 奖励 page) each milestone also shows its native reward icon above the bar:
-- full colour once reached, desaturated before, an accent check when
-- collected and an amber frame on the next one.
function Panels.CreateTrack(parent)
    local theme = Addon.core.UITheme
    local track = CreateFrame("Frame", nil, parent)
    track.caption = theme:CreateText(track, theme.Font.assist, theme.Colors.text)
    track.caption:SetPoint("TOPLEFT"); track.caption:SetPoint("TOPRIGHT"); track.caption:SetHeight(20)
    track.back = track:CreateTexture(nil, "ARTWORK")
    track.fill = track:CreateTexture(nil, "OVERLAY")
    track.here = track:CreateTexture(nil, "OVERLAY", nil, 3)
    track.ticks, track.labels, track.icons = {}, {}, {}
    return track
end

local function MilestoneIcon(track, index)
    local theme = Addon.core.UITheme
    local holder = track.icons[index]
    if holder then return holder end
    holder = CreateFrame("Frame", nil, track, "BackdropTemplate")
    theme:ApplyPixelBackdrop(holder)
    holder.icon = holder:CreateTexture(nil, "ARTWORK")
    holder.icon:SetPoint("TOPLEFT", 1, -1); holder.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    holder.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- Collected: a filled accent corner (shape, not a glyph -- several CJK
    -- client fonts draw ✓ as an empty box).
    holder.check = holder:CreateTexture(nil, "OVERLAY")
    holder.check:SetPoint("BOTTOMRIGHT", -1, 1); holder.check:SetSize(8, 8)
    holder:EnableMouse(true)
    track.icons[index] = holder
    return holder
end

function Panels.RefreshTrack(track, model, width, caption, rich)
    local theme = Addon.core.UITheme
    local colors = theme.Colors
    local iconBand = rich and (MILESTONE_ICON + 6) or 0
    track:SetSize(math.max(1, width), (caption and 52 or 30) + iconBand)
    track.caption:SetShown(caption ~= nil)
    track.caption:SetText(caption or "")
    local top = (caption and 24 or 2) + iconBand
    local total = math.max(1, model.total or 1)
    local barWidth = math.max(1, width - 16)
    track.back:ClearAllPoints(); track.back:SetPoint("TOPLEFT", 8, -top); track.back:SetSize(barWidth, 6)
    track.back:SetColorTexture(colors.lineSoft[1], colors.lineSoft[2], colors.lineSoft[3], colors.lineSoft[4])
    local ratio = math.min(1, (model.earned or 0) / total)
    track.fill:ClearAllPoints(); track.fill:SetPoint("TOPLEFT", 8, -top)
    track.fill:SetSize(math.max(1, barWidth * ratio), 6)
    track.fill:SetColorTexture(colors.accent[1], colors.accent[2], colors.accent[3], 1)
    track.fill:SetShown((model.earned or 0) > 0)
    -- "You are here": a short bright cap at the earned position.
    track.here:ClearAllPoints(); track.here:SetPoint("TOPLEFT", 8 + barWidth * ratio - 1, -(top - 2)); track.here:SetSize(2, 10)
    track.here:SetColorTexture(colors.text[1], colors.text[2], colors.text[3], 1)
    track.here:SetShown(rich == true)
    for index, mark in ipairs(model.marks or {}) do
        local tick = track.ticks[index] or track:CreateTexture(nil, "OVERLAY", nil, 2)
        local label = track.labels[index] or theme:CreateText(track, theme.Font.meta, colors.muted, "CENTER")
        track.ticks[index], track.labels[index] = tick, label
        local x = 8 + barWidth * math.min(1, mark.level / total)
        local color = mark.reached and colors.accent or (mark.next and colors.warning or colors.text)
        tick:ClearAllPoints(); tick:SetPoint("TOPLEFT", x - 1, -(top - 3)); tick:SetSize(3, 12)
        tick:SetColorTexture(color[1], color[2], color[3], 1); tick:Show()
        label:ClearAllPoints(); label:SetPoint("TOP", track, "TOPLEFT", x, -(top + 10)); label:SetSize(40, 14)
        label:SetText(tostring(mark.level)); label:SetTextColor(color[1], color[2], color[3]); label:Show()
        local holder = track.icons[index]
        if rich and mark.icon then
            holder = MilestoneIcon(track, index)
            holder:ClearAllPoints()
            holder:SetPoint("BOTTOM", track, "TOPLEFT", x, -(top - 4))
            holder:SetSize(MILESTONE_ICON, MILESTONE_ICON)
            holder.icon:SetTexture(mark.icon)
            holder.icon:SetDesaturated(not mark.reached)
            holder.icon:SetAlpha(mark.reached and 1 or 0.55)
            local border = mark.reached and colors.accent or (mark.next and colors.warning or colors.lineSoft)
            holder:SetBackdropColor(colors.bg[1], colors.bg[2], colors.bg[3], 1)
            holder:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
            holder.check:SetColorTexture(colors.accent[1], colors.accent[2], colors.accent[3], 1)
            holder.check:SetShown(mark.state == "collected")
            holder.mark = mark
            if mark.tooltip then theme:BindTooltip(holder, mark.tooltip.title, mark.tooltip.lines) else theme:ClearTooltip(holder) end
            holder:Show()
        elseif holder then
            holder:Hide()
        end
    end
    for index = #(model.marks or {}) + 1, #track.ticks do track.ticks[index]:Hide(); track.labels[index]:Hide() end
    for index = #(model.marks or {}) + 1, #track.icons do track.icons[index]:Hide() end
end

-- 配点: characters side by side, one Core character column each. Rows are the
-- spend summary, the three trees and the scan time; unscanned columns are
-- greyed as a whole and never receive placeholder nodes.
function Panels.TraitsModel(account, characters)
    local board = Addon.View.Traits(account, characters)
    local rowHeight = Addon.core.UITheme.Table.rowHeight
    local summary = { kind = "row", label = T("traitsSummary"), cells = {}, height = rowHeight + 10 }
    local trees, stamp, dim = {}, { kind = "row", label = T("traitsScanned"), cells = {} }, {}
    for _, key in ipairs(treeOrder) do trees[key] = { kind = "row", label = T(key), cells = {}, height = rowHeight } end
    for _, row in ipairs(board.rows) do
        local id = row.id
        if row.state == "unscanned" then
            dim[id] = true
            summary.cells[id] = Cell("unscanned")
            for _, key in ipairs(treeOrder) do trees[key].cells[id] = Cell("na") end
            stamp.cells[id] = Cell("unscanned", T("loginToScan"))
        elseif row.state == "staleLocked" then
            -- Captured before the account unlocked Legacy: the character
            -- may well have points now, so it is not shown as locked.
            summary.cells[id] = Cell("staleLocked")
            for _, key in ipairs(treeOrder) do trees[key].cells[id] = Cell("na") end
            stamp.cells[id] = Cell("staleLocked", T("loginToUpdate"))
        elseif row.state == "locked" then
            summary.cells[id] = Cell("locked")
            for _, key in ipairs(treeOrder) do trees[key].cells[id] = Cell("na") end
            stamp.cells[id] = Cell("na")
        else
            local spent, available = row.traits.spent or 0, row.traits.available or 0
            summary.cells[id] = Cell(row.full and "done" or "text", T("usedAvailable", spent, available),
                { segments = { math.min(spent, board.cap), board.cap } })
            if available > 0 then summary.cells[id].nearest = true end
            for _, tree in ipairs(row.trees) do
                local nodes = {}
                for _, node in ipairs(tree.nodes) do
                    nodes[#nodes + 1] = { icon = node.icon, spell = node.spell, rank = node.rank, maxRanks = node.maxRanks,
                        text = node.maxRanks and T("nodeRankMax", node.name, node.rank, node.maxRanks)
                            or T("nodeRank", node.name, node.rank) }
                end
                local target = trees[tree.key]
                if target then
                    -- Spent nodes as icon + name + rank pips; an empty tree
                    -- says so plainly instead of a bare dash.
                    target.cells[id] = #nodes > 0 and Cell("text", "", { nodes = nodes })
                        or Cell("na", T("treeEmpty"))
                    target.height = math.max(target.height, #nodes * Panels.NODE_HEIGHT + 8)
                end
            end
            -- A snapshot older than the account state gets a muted
            -- "may be out of date" note next to its scan time.
            stamp.cells[id] = row.stale and Cell("stale", T("staleAt", row.at or T("state_na")))
                or Cell("text", row.at or T("state_na"))
        end
    end
    local rows = { summary }
    for _, key in ipairs(treeOrder) do rows[#rows + 1] = trees[key] end
    rows[#rows + 1] = stamp
    return { labelTitle = T("traitsHeader"), columns = {}, characters = characters, rows = rows,
        dimColumns = dim, footer = account.earned == 0 and T("locked") or T("traitsFooter") }
end

-- 奖励 reward strip: one flat tile per native reward (icon, quality-coloured
-- name, threshold and state) that fills the page width. Tiles use the panel
-- fill and the shared soft rule; no shadows. Hover shows the game's own item
-- tooltip; shift-click links the item like any other item button.
Panels.REWARD_TILE_HEIGHT = 64
local REWARD_ICON = 40

-- Native item info: C_Item.GetItemInfo where the client has it, else the
-- global GetItemInfo. Item data not cached yet returns nil; the item is then
-- remembered and GET_ITEM_INFO_RECEIVED repaints the page once it arrives.
function Panels.ItemInfo(itemID)
    if not itemID then return end
    local read = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not read then return end
    local name, link, quality = read(itemID)
    if name == nil then
        Panels.pendingItems = Panels.pendingItems or {}
        Panels.pendingItems[itemID] = true
        if Addon.WatchItemInfo then Addon.WatchItemInfo() end
        return
    end
    return name, link, quality
end

local function ShowItemTooltip(tile)
    local item = tile.item
    if not item then return end
    GameTooltip:SetOwner(tile, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    local shown = false
    if item.itemID and GameTooltip.SetItemByID then
        shown = pcall(GameTooltip.SetItemByID, GameTooltip, item.itemID) and GameTooltip:NumLines() > 0
    end
    if not shown and item.itemID then
        shown = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. item.itemID) and GameTooltip:NumLines() > 0
    end
    if not shown then
        GameTooltip:AddLine(item.name or "")
        if item.description then GameTooltip:AddLine(item.description, 1, 1, 1, true) end
    end
    GameTooltip:Show()
end
Panels.ShowItemTooltip = ShowItemTooltip

local function RewardTile(strip, index)
    local tile = strip.tiles[index]
    if tile then return tile end
    local theme = Addon.core.UITheme
    tile = CreateFrame("Button", nil, strip, "BackdropTemplate")
    theme:ApplyPixelBackdrop(tile)
    tile.icon = tile:CreateTexture(nil, "ARTWORK")
    tile.icon:SetSize(REWARD_ICON, REWARD_ICON); tile.icon:SetPoint("LEFT", 10, 0)
    tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tile.iconBorder = tile:CreateTexture(nil, "BORDER")
    tile.iconBorder:SetPoint("TOPLEFT", tile.icon, "TOPLEFT", -1, 1); tile.iconBorder:SetPoint("BOTTOMRIGHT", tile.icon, "BOTTOMRIGHT", 1, -1)
    tile.collected = tile:CreateTexture(nil, "OVERLAY")
    tile.collected:SetSize(8, 8); tile.collected:SetPoint("BOTTOMRIGHT", tile.icon, "BOTTOMRIGHT", 0, 0)
    tile.name = theme:CreateText(tile, theme.Font.body, theme.Colors.text)
    tile.name:SetPoint("TOPLEFT", tile.icon, "TOPRIGHT", 10, -1); tile.name:SetPoint("RIGHT", -8, 0); tile.name:SetHeight(20)
    tile.name:SetWordWrap(false)
    tile.meta = theme:CreateText(tile, theme.Font.assist, theme.Colors.muted)
    tile.meta:SetPoint("BOTTOMLEFT", tile.icon, "BOTTOMRIGHT", 10, 1); tile.meta:SetPoint("RIGHT", -8, 0); tile.meta:SetHeight(18)
    tile.meta:SetWordWrap(false)
    tile:SetScript("OnEnter", ShowItemTooltip)
    tile:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    tile:SetScript("OnClick", function(self)
        local link = self.item and select(2, Panels.ItemInfo(self.item.itemID))
        if link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
    end)
    strip.tiles[index] = tile
    return tile
end

function Panels.CreateRewardStrip(parent)
    local strip = CreateFrame("Frame", nil, parent)
    strip.tiles = {}
    return strip
end

-- Lays the tiles out in one row (two rows when narrow). Returns the height.
function Panels.RefreshRewardStrip(strip, items, width)
    local theme = Addon.core.UITheme
    local colors = theme.Colors
    local count, gap = #items, theme.Space.xs
    local columns = count
    if count > 0 and (width - gap * (count - 1)) / count < 190 then columns = math.ceil(count / 2) end
    columns = math.max(1, columns)
    local rows = count > 0 and math.ceil(count / columns) or 0
    local tileWidth = math.floor((width - gap * (columns - 1)) / columns)
    for index, item in ipairs(items) do
        local tile = RewardTile(strip, index)
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", strip, "TOPLEFT", column * (tileWidth + gap), -row * (Panels.REWARD_TILE_HEIGHT + gap))
        tile:SetSize(tileWidth, Panels.REWARD_TILE_HEIGHT)
        tile.item = item
        local border = item.reached and colors.accent or (item.next and colors.warning or colors.lineSoft)
        tile:SetBackdropColor(colors.panel[1], colors.panel[2], colors.panel[3], colors.panel[4] or 1)
        tile:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
        tile.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        tile.icon:SetDesaturated(not item.reached)
        tile.icon:SetAlpha(item.reached and 1 or 0.6)
        -- Native item quality colours the name (and icon frame) once the
        -- client has the item; otherwise the theme text colour is kept.
        local quality = select(3, Panels.ItemInfo(item.itemID))
        local qualityColor = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        if qualityColor then
            tile.name:SetTextColor(qualityColor.r, qualityColor.g, qualityColor.b)
            tile.iconBorder:SetColorTexture(qualityColor.r, qualityColor.g, qualityColor.b, 0.9)
        else
            tile.name:SetTextColor(colors.text[1], colors.text[2], colors.text[3])
            tile.iconBorder:SetColorTexture(colors.lineSoft[1], colors.lineSoft[2], colors.lineSoft[3], colors.lineSoft[4])
        end
        tile.name:SetText(item.name or "")
        local status = item.state == "pending" and T("pointsLeft", item.remaining) or T("state_" .. item.state)
        tile.meta:SetText(T("rewardMeta", item.level, status))
        local metaColor = item.state == "collected" and colors.accent
            or (item.state == "claimAt" and colors.warning or (item.next and colors.warning or colors.muted))
        tile.meta:SetTextColor(metaColor[1], metaColor[2], metaColor[3])
        tile.collected:SetColorTexture(colors.accent[1], colors.accent[2], colors.accent[3], 1)
        tile.collected:SetShown(item.state == "collected")
        tile:Show()
    end
    for index = count + 1, #strip.tiles do strip.tiles[index]:Hide() end
    local height = rows * Panels.REWARD_TILE_HEIGHT + math.max(0, rows - 1) * gap
    strip:SetSize(math.max(1, width), math.max(1, height))
    strip.columns, strip.rowsUsed = columns, rows
    return height
end

-- Hover preview: compact read-only projection of the same snapshot.
function Panels.HoverModel(account, characters)
    local hover = Addon.View.Hover(account, characters)
    local rows = {}
    for _, row in ipairs(hover.rows) do
        local state = row.traits and (row.full and "done" or "text") or "unscanned"
        if row.stale then state = "stale" end
        local traits = Cell(state, row.traitsText)
        if row.traits and not row.stale and (row.traits.available or 0) > 0 then traits.nearest = true end
        rows[#rows + 1] = { kind = "row", classIcon = row.class,
            label = row.current and T("currentName", row.name) or row.name,
            fixed = { traits, Cell(row.closest == T("state_na") and "na" or "text", row.closest) } }
    end
    return hover, { labelTitle = T("colCharacter"), columns = { T("colTraits"), T("colClosest") }, rows = rows,
        footer = hover.pending, emptyText = T("noCharacters") }
end

-- Hover geometry from the actual rows: title, reward track, table (header,
-- one row per admitted character, pending-count footer) and the hint line.
-- The table viewport is exactly rows × rowHeight, so a hover that Core does
-- not clamp to the safe screen height never shows a scrollbar.
function Panels.HoverLayout(count)
    local theme = Addon.core.UITheme
    local inset, gap = theme.Geometry.previewInset, theme.Space.xxs
    local layout = { titleTop = inset, titleHeight = 20, hintHeight = 16, bottomInset = gap }
    layout.trackTop = layout.titleTop + layout.titleHeight + gap
    layout.gridTop = layout.trackTop + Panels.TRACK_HEIGHT + gap
    local body = count > 0 and count * theme.Table.rowHeight or theme.Space.md + theme.Table.rowHeight
    layout.gridHeight = theme.Table.headerHeight + body + theme.Table.rowHeight
    layout.total = layout.gridTop + layout.gridHeight + gap + layout.hintHeight + layout.bottomInset
    return layout
end

-- Natural table width of the hover: widest label and value per column.
function Panels.HoverNaturalWidth(model)
    local theme = Addon.core.UITheme
    local insets = theme.Table.cellPadding * 2 + theme.Table.iconTextRasterTolerance
    local widths = { theme:MeasureText(theme.Font.body, model.labelTitle or "") }
    for index, title in ipairs(model.columns or {}) do widths[index + 1] = theme:MeasureText(theme.Font.assist, title) end
    for _, row in ipairs(model.rows) do
        widths[1] = math.max(widths[1], theme:MeasureText(theme.Font.body, row.label or "") + (row.classIcon and 19 or 0))
        for index, cell in ipairs(row.fixed or {}) do
            widths[index + 1] = math.max(widths[index + 1] or 0, theme:MeasureText(theme.Font.assist, cell.text or ""))
        end
    end
    local total = 0
    for index, width in ipairs(widths) do total = total + math.min(width, index == 1 and 150 or 260) + insets end
    return math.max(total, theme:MeasureText(theme.Font.assist, model.footer or ""))
end

-- Whole hover window (Core adds nothing on top of GetHoverMetrics).
function Panels.HoverMetrics(count, naturalWidth)
    local theme = Addon.core.UITheme
    local shellWidth = theme.Geometry.shellBorder * 2
    local shellHeight = theme.Geometry.titleBar + theme.Geometry.shellBorder * 2
    local layout = Panels.HoverLayout(count)
    local width = math.max(460, math.min(820, math.ceil((naturalWidth or 604) + theme.Space.xs * 2 + shellWidth)))
    return { minWidth = 460, preferredWidth = width,
        minHeight = Panels.HoverLayout(math.min(1, count)).total + shellHeight,
        preferredHeight = layout.total + shellHeight, horizontalOverflow = "content", verticalOverflow = "content" }
end
