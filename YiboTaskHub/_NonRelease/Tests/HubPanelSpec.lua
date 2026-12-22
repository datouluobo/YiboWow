-- HubPanelSpec: the standalone hub panel (redo plan §5.3, §5.4) over the
-- frame fixture with the real Core theme controls.
-- Covers: /yth opens / selects tabs; three tabs render; 现在 groups, source
-- filter, snooze / ignore and restore of every hidden layer; 需求 list,
-- pause / resume / remove (with confirmation), quantity and character
-- edits through the source, evaluation and who-has / who-can rows,
-- pending configuration from Hooks.ConfigureNeed, LocateNeed focus; notes
-- add / edit / done / delete; 关注 toggles, notify mode, enum / bool params,
-- settings switches and the Core settings registration; 中枢图标大小 slider
-- writing the hub feed frame's Core appearance (same value as Core's 收缩尺寸).
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/HubPanelSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("HubPanelSpec")
local Check = C.Check

local GUID = "Player-Hub-1"
local function Opp(id, interestID, extra)
    local value = { id = id, title = "T " .. id, interestID = interestID, kind = "buy", scope = "character", priority = 2 }
    for k, v in pairs(extra or {}) do value[k] = v end
    return value
end
local function Row(panel, id) for _, row in ipairs(panel.lastRows or {}) do if row.id == id then return row end end end
local function HasText(panel, text)
    for _, row in ipairs(panel.lastRows or {}) do
        if row.text == text or row.label == text or (row.text and row.text:find(text, 1, true)) then return true end
    end
    return false
end
local function Widgets(panel, kind)
    local count = 0
    for key, widget in pairs(panel.frame.pool) do if key:match("^" .. kind .. ":") and widget.shown then count = count + 1 end end
    return count
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target, { guid = GUID })
    local env, core, addon = hub.env, hub.core, hub.addon
    local Panel, Needs, I, S = addon.HubPanel, addon.Needs, addon.Interests, addon.Snooze
    local L = function(...) return addon:T(...) end
    Panel.confirmDirect = nil
    local frameMethods = getmetatable(env.CreateFrame("EditBox")).__index
    frameMethods.SetNumeric = function(self, value) self.numericMode = value == true end
    frameMethods.SetMaxLetters = function(self, value) self.maxLettersValue = value end

    -- /yth.
    Check(env.SLASH_YIBOTASKHUB1 == "/yth" and env.SlashCmdList.YIBOTASKHUB, target .. ": /yth registered")
    env.SlashCmdList.YIBOTASKHUB("")
    Check(Panel:IsShown() and Panel.tab == "now", target .. ": /yth opens the panel on 现在")
    Check(env.YiboTaskHubPanel == Panel.frame and Panel.frame.title.text == L("HUB.TITLE"), target .. ": named panel frame with title")
    Check(Panel.frame.tabs.activeID == "now", target .. ": tab bar marks 现在")
    env.SlashCmdList.YIBOTASKHUB("needs")
    Check(Panel.tab == "needs" and Panel.frame.tabs.activeID == "needs", target .. ": /yth needs")
    env.SlashCmdList.YIBOTASKHUB("interests")
    Check(Panel.tab == "interests", target .. ": /yth interests")
    local before = #env.TEST_MESSAGES
    env.SlashCmdList.YIBOTASKHUB("status")
    Check(#env.TEST_MESSAGES == before + 1 and env.TEST_MESSAGES[#env.TEST_MESSAGES]:find(L("STATUS.LINE", 0, 0, 0, 0), 1, true), target .. ": /yth status prints")
    Panel.frame.close.scripts.OnClick(Panel.frame.close)
    Check(not Panel:IsShown(), target .. ": × closes")
    Check(Panel.frame.tabs.buttons.needs and Panel:SelectTab("bogus") == nil, target .. ": tab buttons; invalid tab refused")

    -- Sources.
    H.Owner(core, "PanelSource"); H.Owner(core, "OtherSource")
    local targets = H.Targets(hub, "PanelSource", "PanelSource:items")
    local needA = Needs:Add({ providerID = "PanelSource:items", objectID = 2589, scope = { mode = "character", characterID = GUID }, conditions = { count = 20 } })
    local produce = function(request)
        return {
            Opp("here:1", "PanelSource:vendors", { scope = "here", where = { uiMapID = 1415, x = 0.5, y = 0.5, label = "Grim" }, priority = 1 }),
            Opp("cur:1", "PanelSource:vendors", { needID = needA.id, who = { GUID }, kind = "craft" }),
            Opp("alt:1", "PanelSource:vendors", { scope = "account", who = { "Player-Alt-2" }, needID = needA.id, kind = "send" }),
        }
    end
    local source = H.Provider(hub, "PanelSource", "PanelSource:opps", { triggers = { "zone" }, needs = true,
        types = { { id = "PanelSource:vendors", title = "Vendors", description = "Vendor items", defaultEnabled = true, priority = 1,
            params = { { id = "mode", label = "Mode", default = "near", options = { { value = "near", label = "Near" }, { value = "all", label = "All" } } },
                { id = "bound", label = "Bound only", default = false }, { id = "list", default = { "a" } } } } },
        produce = produce })
    local other = H.Provider(hub, "OtherSource", "OtherSource:opps", { triggers = { "zone" },
        types = { { id = "OtherSource:mail", title = "Mail", defaultEnabled = true, priority = 3 } },
        produce = function() return { Opp("mail:1", "OtherSource:mail", { kind = "collect" }) } end })
    source.register(); other.register(); hub.run(1)
    local db = core.Database:GetDB()
    db.characters.byID["Player-Alt-2"] = { id = "Player-Alt-2", name = "Stormy", realm = "ProbeRealm", class = "MAGE" }
    if core.Characters.InvalidateAllCache then core.Characters:InvalidateAllCache() end

    -- 现在.
    Panel:Open("now")
    Check(Row(Panel, "opp:here:1") and Row(Panel, "opp:cur:1") and Row(Panel, "opp:alt:1") and Row(Panel, "opp:mail:1"), target .. ": 现在 lists all opportunities")
    Check(HasText(Panel, L("HUB.SECTION.here")) and HasText(Panel, L("HUB.SECTION.current")) and HasText(Panel, L("HUB.SECTION.others")), target .. ": grouped sections")
    Check(Row(Panel, "opp:alt:1").sub:find("Stormy", 1, true), target .. ": other character short name")
    Check(Row(Panel, "opp:here:1").tone == "warning", target .. ": priority 1 tone")
    Check(Widgets(Panel, "item") >= 4 and Widgets(Panel, "label") >= 3 and Widgets(Panel, "choice") == 1, target .. ": rows rendered with pooled widgets")
    local filter = Row(Panel, "filter")
    Check(#filter.options == 3, target .. ": filter offers all + each source")
    filter.onChange("OtherSource:opps")
    Check(Row(Panel, "opp:mail:1") and not Row(Panel, "opp:here:1"), target .. ": filter by source plugin")
    Row(Panel, "filter").onChange("")
    Check(Row(Panel, "opp:here:1"), target .. ": filter cleared")
    Check(HasText(Panel, L("PANEL.HIDDEN", 0)) and HasText(Panel, L("PANEL.HIDDEN_EMPTY")), target .. ": hidden list empty")

    -- Snooze / ignore from the panel, then restore all layers.
    Panel:Run("opp:here:1", "ignore"); hub.run(1)
    Check(not Row(Panel, "opp:here:1") and Row(Panel, "ignored:buy:here:1"), target .. ": ignore hides and lists the item")
    Panel:Run("opp:mail:1", "snooze"); hub.run(1)
    Check(Row(Panel, "snoozed:collect:mail:1") and not Row(Panel, "opp:mail:1"), target .. ": snooze lists the item")
    S:BlockZone(1415, "Valley"); S:SkipZone(1416); I:SetEnabled("OtherSource:mail", false); hub.run(1)
    Check(Row(Panel, "zone:1415") and Row(Panel, "zone:1416") and Row(Panel, "interest:OtherSource:mail"), target .. ": zones and interests listed")
    Check(HasText(Panel, L("PANEL.HIDDEN", 5)), target .. ": hidden count")
    for _, id in ipairs({ "ignored:buy:here:1", "snoozed:collect:mail:1", "zone:1415", "zone:1416", "interest:OtherSource:mail" }) do
        Panel:Run(id, "restore")
    end
    hub.run(1)
    Check(HasText(Panel, L("PANEL.HIDDEN", 0)) and Row(Panel, "opp:here:1") and Row(Panel, "opp:mail:1"), target .. ": restore brings everything back")
    local pinned
    addon.MapPin.Place = function(_, where) pinned = where; return "text" end
    Panel:Run("opp:here:1", "pin")
    Check(pinned and pinned.uiMapID == 1415, target .. ": pin action")
    addon.MapPin.Place = nil
    local activations = #source.activations
    Panel:Run("opp:cur:1", "source")
    Check(#source.activations == activations + 1, target .. ": open source action")

    -- 需求.
    Needs:Evaluate()
    Panel:SelectTab("needs")
    Check(Row(Panel, "need:" .. needA.id) and HasText(Panel, L("PANEL.NEEDS_GUIDE")), target .. ": needs list with add guidance")
    Panel:Run("need:" .. needA.id, "toggle")
    Check(Row(Panel, "qty:" .. needA.id) and Row(Panel, "char:" .. needA.id), target .. ": expanded need shows quantity and character")
    Check(HasText(Panel, L("PANEL.WHO_CAN", "ProbeCharacter", "T cur:1")), target .. ": who can do")
    Check(HasText(Panel, L("PANEL.WHO_HAS", "Stormy", "T alt:1")), target .. ": who has")
    Check(HasText(Panel, L("PANEL.EVALUATION", "")), target .. ": evaluation summary")
    Check(Panel:SetQuantity(needA.id, "35") and Needs:Get(needA.id).intent.conditions.count == 35, target .. ": quantity edit re-normalized")
    Check(Panel:SetQuantity(needA.id, "0") == nil and Needs:Get(needA.id).intent.conditions.count == 35, target .. ": invalid quantity refused")
    Row(Panel, "qty:" .. needA.id).onSubmit("40")
    Check(Needs:Get(needA.id).intent.conditions.count == 40, target .. ": quantity input submit")
    Check(Panel:SetCharacter(needA.id, "Player-Alt-2") and Needs:Get(needA.id).intent.scope.characterID == "Player-Alt-2", target .. ": character edit")
    Row(Panel, "char:" .. needA.id).onChange(GUID)
    Check(Needs:Get(needA.id).intent.scope.characterID == GUID, target .. ": character dropdown")
    Panel:Run("need:" .. needA.id, "pause")
    Check(Needs:Get(needA.id).state == "paused" and Row(Panel, "need:" .. needA.id).tone == "muted", target .. ": pause")
    Panel:Run("need:" .. needA.id, "resume")
    Check(Needs:Get(needA.id).state == "active", target .. ": resume")
    local confirmed
    core.ItemConfirmation.Show = function(_, options) confirmed = options; return options end
    Panel:Run("need:" .. needA.id, "remove")
    Check(confirmed and Needs:Get(needA.id), target .. ": remove asks first")
    confirmed.OnAccept()
    Check(Needs:Get(needA.id) == nil and not Row(Panel, "need:" .. needA.id) and HasText(Panel, L("PANEL.NEEDS_EMPTY")), target .. ": remove after confirm")

    -- Pending configuration and LocateNeed through the hooks.
    Panel:Close()
    Check(addon.Hooks.ConfigureNeed({ providerID = "PanelSource:items", objectID = 77, scope = { mode = "character", characterID = GUID },
        conditions = { missing = true } }) == true, target .. ": ConfigureNeed hook opens the panel")
    Check(Panel:IsShown() and Panel.tab == "needs" and Row(Panel, "pending:count"), target .. ": pending field from needsConfiguration")
    Check(Row(Panel, "pending:count").kind == "stepper" and Row(Panel, "pending:count").value == 1, target .. ": number field is a prefilled stepper, not free text")
    Row(Panel, "pending:count").onStep(1); Row(Panel, "pending:count").onStep(1)
    Check(Row(Panel, "pending:count").value == 3, target .. ": stepper + changes the value")
    Row(Panel, "pending:count").onStep(-1)
    Check(Row(Panel, "pending:count").value == 2, target .. ": stepper - changes the value")
    Check(HasText(Panel, L("PANEL.CONFIGURE_TITLE", "ProbeCharacter", "")), target .. ": form title names the character")
    local added = Panel:SubmitPending()
    Check(added and added.id and Needs:Get(added.id).intent.conditions.count == 2 and Panel.pending == nil, target .. ": pending need added")
    Panel:Close()
    Check(addon.Hooks.LocateNeed(added.id) == true and Panel:IsShown() and Panel.focusNeed == added.id and Panel.expanded[added.id], target .. ": LocateNeed focuses the need")
    Check(Row(Panel, "need:" .. added.id).highlight == true, target .. ": located need highlighted")
    Check(addon.Hooks.LocateNeed("need:missing") == false, target .. ": unknown need not located")

    -- Choice form: a source with enum / boolean / number fields renders a
    -- dropdown, a toggle and a stepper with one-line help; never free text.
    local levels = {}
    for rank = 1, 8 do levels[rank] = { value = rank, label = "L" .. rank } end
    local formFields = {
        { id = "rank", label = "Level", kind = "select", options = levels, description = "Rank help" },
        { id = "notify", label = "Remind", kind = "boolean" },
        { id = "amount", label = "Amount", kind = "number", default = 5, min = 1, max = 6, step = 1, description = "Amount help" },
    }
    assert(core.Contracts:Register("PanelSource", { kind = "provider", name = "action.targets", providerID = "PanelSource:form",
        version = { major = 1, minor = 1 }, methods = {
            GetEntry = function() return { title = "Form", pageID = "x" } end,
            Normalize = function(request)
                local intent, c = request.intent, request.intent.conditions or {}
                if not c.rank or not c.amount then return { needsConfiguration = true, fields = formFields } end
                return { intent = { providerID = "PanelSource:form", objectID = intent.objectID, scope = { mode = "character", characterID = intent.scope.characterID },
                    conditions = { rank = c.rank, amount = c.amount, notify = c.notify == true }, repeatPolicy = "once" },
                    identity = "form:" .. intent.objectID, title = "Form " .. intent.objectID .. " r" .. c.rank .. " x" .. c.amount, fields = formFields }
            end,
            Evaluate = function() return { evaluations = {} } end } }))
    local formIntent = { providerID = "PanelSource:form", objectID = 9, title = "Faction 9", scope = { mode = "character", characterID = GUID }, conditions = {} }
    Check(Needs:Add(formIntent).needsConfiguration == true, target .. ": a field without default still needs a choice")
    addon.Hooks.ConfigureNeed(formIntent)
    local rankRow, notifyRow, amountRow = Row(Panel, "pending:rank"), Row(Panel, "pending:notify"), Row(Panel, "pending:amount")
    Check(rankRow and rankRow.kind == "choice" and #rankRow.options == 8 and rankRow.options[7].label == "L7", target .. ": enum renders a dropdown of labels")
    Check(notifyRow and notifyRow.kind == "check" and notifyRow.checked == false, target .. ": boolean renders a toggle")
    Check(amountRow and amountRow.kind == "stepper" and amountRow.value == 5, target .. ": number renders a stepper prefilled with the default")
    Check(HasText(Panel, "Rank help") and HasText(Panel, "Amount help") and HasText(Panel, L("PANEL.CHARACTER_HELP")) == false,
        target .. ": one-line help per field")
    Check(HasText(Panel, L("PANEL.CONFIGURE_TITLE", "ProbeCharacter", "Faction 9")), target .. ": title 加入行动中心：<角色> · <项目>")
    for _, row in ipairs(Panel.lastRows) do
        Check(not (row.id and row.id:find("^pending:") and row.kind == "input"), target .. ": no free-text field in the form (" .. tostring(row.id) .. ")")
    end
    Check(Widgets(Panel, "stepper") >= 1, target .. ": stepper widget rendered")
    amountRow.onStep(1); amountRow = Row(Panel, "pending:amount")
    Check(amountRow.value == 6, target .. ": stepper +")
    amountRow.onStep(1)
    Check(Row(Panel, "pending:amount").value == 6, target .. ": stepper clamps to max")
    rankRow.onChange(7); notifyRow.onToggle(true)
    local formAdded = Panel:SubmitPending()
    local formNeed = formAdded and Needs:Get(formAdded.id)
    Check(formNeed and formNeed.intent.conditions.rank == 7 and formNeed.intent.conditions.amount == 6 and formNeed.intent.conditions.notify == true,
        target .. ": choices saved")
    -- 调整… reopens the same form for an existing need, saved via Update.
    Panel:Run("need:" .. formAdded.id, "adjust")
    Check(Panel.pending and Panel.pending.needID == formAdded.id and Row(Panel, "pending:rank").value == 7 and Row(Panel, "pending:amount").value == 6,
        target .. ": adjust prefills the current values")
    Check(Row(Panel, "pending:character") and Row(Panel, "pending:character").value == GUID, target .. ": adjust offers the character choice")
    Row(Panel, "pending:rank").onChange(8)
    Check(Panel:SubmitPending() and Needs:Get(formAdded.id).intent.conditions.rank == 8 and #Needs:List({ providerID = "PanelSource:form" }) == 1,
        target .. ": adjust saves in place")
    assert(Needs:Remove(formAdded.id))

    -- Notes CRUD.
    Check(Row(Panel, "note") and HasText(Panel, L("PANEL.NOTES_EMPTY")), target .. ": notes input and empty text")
    -- The 备忘 box accepts any text, even after a numeric field used the slot.
    local noteRow = Row(Panel, "note")
    Check(noteRow.numeric == false and noteRow.maxLetters == Needs.NOTE_MAX and Needs.NOTE_MAX == 120, target .. ": note input is text, 120 characters")
    local noteWidget
    for key, widget in pairs(Panel.frame.pool) do if key:match("^input:") and widget.row and widget.row.id == "note" then noteWidget = widget end end
    Check(noteWidget and noteWidget.control.numericMode == false and noteWidget.control.maxLettersValue == 120, target .. ": rendered note box is not numeric")
    Panel:RenderRow(noteWidget, false, { kind = "input", id = "probe", numeric = true, maxLetters = 6 }, 400)
    Check(noteWidget.control.numericMode == true, target .. ": probe numeric row on the pooled widget")
    Panel:Refresh()
    Check(noteWidget.control.numericMode == false and noteWidget.control.maxLettersValue == 120, target .. ": pooled note box resets numeric mode")
    Row(Panel, "note").onSubmit("备忘abc")
    local mixed = Needs:ListNotes()
    Check(#mixed == 1 and mixed[1].text == "备忘abc", target .. ": note keeps Chinese and letters")
    assert(Needs:RemoveNote(mixed[1].id))
    Needs:AddNote(string.rep("备", 130))
    local long = Needs:ListNotes()[1]
    Check(long.text == string.rep("备", 120), target .. ": long Chinese note cut at 120 characters on a UTF-8 boundary")
    assert(Needs:RemoveNote(long.id))
    Row(Panel, "note").onSubmit("Buy flasks")
    local notes = Needs:ListNotes()
    Check(#notes == 1 and notes[1].text == "Buy flasks" and Row(Panel, "note:" .. notes[1].id), target .. ": note added")
    Check(Panel:SubmitNote("   ") == nil and #Needs:ListNotes() == 1, target .. ": empty note refused")
    Panel:Run("note:" .. notes[1].id, "edit")
    Check(Panel.noteEdit == notes[1].id and Row(Panel, "note").value == "Buy flasks", target .. ": edit loads the note")
    Row(Panel, "note").onSubmit("Buy 5 flasks")
    Check(Needs:GetNote(notes[1].id).text == "Buy 5 flasks" and Panel.noteEdit == nil, target .. ": note edited")
    Row(Panel, "note:" .. notes[1].id).onToggle(true)
    Check(Needs:GetNote(notes[1].id).done == true and Row(Panel, "note:" .. notes[1].id).check == true, target .. ": note done")
    Panel:Run("note:" .. notes[1].id, "delete")
    Check(#Needs:ListNotes() == 0, target .. ": note deleted")

    -- 关注.
    Panel:SelectTab("interests")
    local vendors = Row(Panel, "interest:PanelSource:vendors")
    Check(vendors and vendors.checked == true and vendors.sub == L("PANEL.PRIORITY", L("PANEL.PRIORITY.high")) and vendors.tooltip == "Vendor items",
        target .. ": interest toggle with priority and description")
    Check(HasText(Panel, "PanelSource") and HasText(Panel, "OtherSource"), target .. ": grouped by provider")
    local notify = Row(Panel, "notify:PanelSource:vendors")
    Check(notify and notify.value == "both" and #notify.options == 3, target .. ": notify mode choice")
    notify.onChange("chat")
    Check(I:GetNotify("PanelSource:vendors") == "chat", target .. ": notify mode set")
    local mode = Row(Panel, "param:PanelSource:vendors:mode")
    Check(mode and mode.kind == "choice" and mode.value == "near", target .. ": enum param")
    mode.onChange("all")
    Check(I:GetParams("PanelSource:vendors").mode == "all", target .. ": enum param saved")
    local bound = Row(Panel, "param:PanelSource:vendors:bound")
    Check(bound and bound.kind == "check", target .. ": bool param")
    bound.onToggle(true)
    Check(I:GetParams("PanelSource:vendors").bound == true, target .. ": bool param saved")
    Check(Row(Panel, "param:PanelSource:vendors:list") == nil, target .. ": complex params are not edited here")
    Row(Panel, "interest:PanelSource:vendors").onToggle(false)
    Check(not I:IsEnabled("PanelSource:vendors") and not Row(Panel, "notify:PanelSource:vendors"), target .. ": interest off hides its options")
    Row(Panel, "interest:PanelSource:vendors").onToggle(true)
    Check(I:IsEnabled("PanelSource:vendors"), target .. ": interest back on")
    for _, id in ipairs({ "chatDefault", "sound", "autoExpand" }) do Check(Row(Panel, "setting:" .. id), target .. ": setting " .. id) end
    Row(Panel, "setting:sound").onToggle(true)
    Check(addon.db.settings.sound == true, target .. ": sound setting saved")
    Check(Widgets(Panel, "check") >= 5, target .. ": checkboxes rendered")

    -- Core settings workbench registration.
    local page = core.AccountView._pages.taskhub
    local registered = page.settings
    Check(registered and page.title == L("HUB.TITLE") and not core.SettingsRegistry._panels.YiboTaskHub,
        target .. ": settings belong to the account page without a duplicate standalone panel")
    local host = env.CreateFrame("Frame", nil, env.UIParent)
    local height = registered.CreateSettingsPanel(host, {})
    Check(type(height) == "number" and height > 0 and host.yiboTaskHub[2].checked == true, target .. ": settings panel renders current values")
    host.yiboTaskHub[2].scripts.OnClick(host.yiboTaskHub[2])
    Check(addon.db.settings.sound == false, target .. ": settings panel toggles")
    host.yiboTaskHub.open.scripts.OnClick(host.yiboTaskHub.open)
    Check(Panel:IsShown() and Panel.tab == "interests", target .. ": settings panel opens the 关注 tab")

    -- 中枢外观 (2026-12-18): Core's shared appearance editor for the hub
    -- feed frame (icon, size, badge), auto expand, collapsed state, and a
    -- deep link to Core's 悬浮框 · 外观.  One saved value: Core's settings.
    local FF, Settings = core.FloatingFrames, addon.Settings
    local hubFrameID = core.FloatingFeeds:FindFrame("YiboTaskHub:hub")
    Check(hubFrameID and addon.HubFeed:GetFrameID() == hubFrameID, target .. ": hub feed frame found through Core")
    local controls = host.yiboTaskHub
    Check(controls.appearanceHeading.text == L("SETTINGS.HUB_APPEARANCE"), target .. ": 中枢外观 section")
    Check(not (controls.iconSize and controls.iconSize:IsShown()), target .. ": the separate size slider is gone")
    local editor = controls.editor
    local EditorRow = function(key) return core.FloatingSettings:GetEditorRow(editor, key) end
    Check(editor and EditorRow("floating.appearance.collapseIcon") and EditorRow("floating.appearance.badge")
        and EditorRow("floating.appearance.badgeFlash") and not EditorRow("floating.appearance.background"),
        target .. ": Core editor shows the collapse and icon controls only")
    -- Default icon: TaskHub's own media icon, not Core's.
    local preview = EditorRow("floating.appearance.collapseIconPreview")
    Check(preview.icon == addon.HubFeed.ICON and preview.iconSource == "describe" and addon.HubFeed.ICON:find("YiboTaskHubIcon", 1, true),
        target .. ": automatic hub icon is TaskHub's icon")
    local size = EditorRow("floating.appearance.collapseSize")
    Check(size.slider.min == 16 and size.slider.max == 64 and size.slider:GetValue() == FF:GetAppearance(hubFrameID, "collapseSize"),
        target .. ": size slider shows Core's value")
    size.slider.bar:SetValue(40)
    Check(FF:GetAppearance(hubFrameID, "collapseSize") == 40 and core.Database:GetDB().settings.floatingDisplay.frames[hubFrameID].appearance.collapseSize == 40,
        target .. ": size writes the hub frame's Core appearance")
    Check(Settings:GetHubIconSize() == 40 and addon.db.settings.hubIconSize == nil, target .. ": one saved value, nothing duplicated in TaskHub")
    FF:Collapse(hubFrameID); hub.run(1)
    local hubCollapsed = FF:GetCollapsedWidget(hubFrameID)
    Check(hubCollapsed:IsShown() and hubCollapsed:GetWidth() == 40 and hubCollapsed.icon.texture == addon.HubFeed.ICON
        and not hubCollapsed.iconCropped, target .. ": collapsed hub renders TaskHub's icon at the chosen size")
    -- Icon picker: chosen icon reaches the collapsed hub.
    local picked
    local original = core.ShowIconPicker
    core.ShowIconPicker = function(_, config) picked = config end
    EditorRow("floating.appearance.collapseIcon"):Fire("OnClick")
    Check(picked and picked.autoTexture == addon.HubFeed.ICON, target .. ": picker offers TaskHub's icon as 自动")
    picked.onConfirm(134400); hub.flush()
    Check(FF:GetAppearance(hubFrameID, "collapseIcon") == 134400 and hubCollapsed.icon.texture == 134400, target .. ": chosen hub icon rendered")
    core.ShowIconPicker = original
    -- Core's page writes; TaskHub's section reads the same values.
    FF:SetAppearance(hubFrameID, "collapseSize", 18)
    FF:SetAppearance(hubFrameID, "collapseIcon", nil)
    hub.flush()
    registered.CreateSettingsPanel(host, {})
    editor = host.yiboTaskHub.editor
    Check(core.FloatingSettings:GetEditorRow(editor, "floating.appearance.collapseSize").slider:GetValue() == 18
        and Settings:GetHubIconSize() == 18, target .. ": both settings agree")
    Check(hubCollapsed.icon.texture == addon.HubFeed.ICON, target .. ": back to TaskHub's icon")
    Check(Settings:SetHubIconSize(8) == 16, target .. ": SetHubIconSize clamps to 16")
    -- Collapsed state and auto expand.
    Check(host.yiboTaskHub.collapsed.checked == true, target .. ": collapsed state shown")
    host.yiboTaskHub.collapsed.scripts.OnClick(host.yiboTaskHub.collapsed); hub.run(1)
    Check(not FF:IsCollapsed(hubFrameID), target .. ": unchecking expands the hub")
    host.yiboTaskHub.collapsed.scripts.OnClick(host.yiboTaskHub.collapsed); hub.run(1)
    Check(FF:IsCollapsed(hubFrameID), target .. ": checking collapses it")
    Check(host.yiboTaskHub[3] and host.yiboTaskHub[3].settingID == "autoExpand", target .. ": auto expand in 中枢外观")
    -- Deep link: Core's 悬浮框 · 外观 with the hub selected.
    host.yiboTaskHub.appearanceLink.scripts.OnClick(host.yiboTaskHub.appearanceLink)
    Check(core.AccountView.settingsTargetPageID == "floatingAppearance"
        and core.AccountView._settingsKit.floating.appearanceSelected == hubFrameID, target .. ": link opens the appearance page on the hub")
    core.AccountView.frame:Hide()
    -- Collapsed widget menu 外观… does the same.
    FF:OpenCollapsedMenu(hubFrameID, hubCollapsed)
    FF:RunMenuItem("appearance")
    Check(core.AccountView.settingsTargetPageID == "floatingAppearance"
        and core.AccountView._settingsKit.floating.appearanceSelected == hubFrameID, target .. ": right-click 外观… opens the hub's appearance")
    local settingsButton, settingsCount = nil, 0
    for _, button in ipairs(core.AccountView.frame.navButtons) do
        if button:IsShown() and button.label:GetText() == L("HUB.TITLE") then
            settingsButton, settingsCount = button, settingsCount + 1
        end
    end
    Check(settingsCount == 1 and settingsButton.settingsTargetID == "taskhub", target .. ": exactly one Action Hub settings entry")
    settingsButton:Fire("OnClick")
    Check(core.AccountView.settingsTargetPageID == "taskhub", target .. ": sidebar opens Action Hub business settings")
    core.AccountView.frame:Hide()
    -- Older Core without the shared editor: the size slider fallback.
    local shared = core.FloatingSettings
    core.FloatingSettings = nil
    local legacy = env.CreateFrame("Frame", nil, env.UIParent)
    registered.CreateSettingsPanel(legacy, {})
    Check(legacy.yiboTaskHub.iconSize and legacy.yiboTaskHub.iconSize.available and legacy.yiboTaskHub.iconSize:GetValue() == 16
        and legacy.yiboTaskHub.appearanceNote.text == L("SETTINGS.HUB_APPEARANCE_CORE_OLD"), target .. ": older Core keeps the size slider")
    core.FloatingSettings = shared
    FF:Expand(hubFrameID)
end

C.Done()
