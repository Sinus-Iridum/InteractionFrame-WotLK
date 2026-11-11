-- InteractionFrame - configuration interface
-- Uses Blizzard UI templates and APIs available to the original 3.3.5a client.

local IF = _G.InteractionFrame
if not IF then
    return
end

local PAGE_INFO = {
    ["Overview"] = {
        title = "Overview",
        description = "InteractionFrame status and quick access to its settings.",
    },
    ["General"] = {
        title = "General",
        description = "General preferences for InteractionFrame.",
    },
    ["Keybindings"] = {
        title = "Keybindings",
        description = "Contextual keys for gossip options, quest entries, rewards, and explicit quest advancement.",
    },
    ["Automation"] = {
        title = "Automation",
        description = "Optional fast quest interactions and conservative single-option gossip handling.",
    },
    ["NPC Rules"] = {
        title = "NPC Rules",
        description = "Browse NPCs and edit per-NPC automation, priorities, and exceptions in one workspace.",
    },
    ["Quest Rules"] = {
        title = "Quest Rules",
        description = "Per-quest automation choices, Never Automate safety, and learned repeatable-quest requirements.",
    },
    ["Gossip Menu"] = {
        title = "Gossip Menu",
        description = "Native Blizzard visuals remain the default; optional safe overlays and an external utility dock can enhance standard gossip menus.",
    },
    ["Safety"] = {
        title = "Safety",
        description = "Automation activation/suppression gates and conservative rules that keep ambiguous interactions manual.",
    },
    ["Profiles & Transfer"] = {
        title = "Profiles & Transfer",
        description = "Named settings profiles plus validated, data-only text import/export for moving InteractionFrame setups between characters or installs.",
    },
    ["Diagnostics & Help"] = {
        title = "Diagnostics & Help",
        description = "Build information, detected interaction context, diagnostic settings, and support commands.",
    },
}

local PAGE_ORDER = {
    "Overview",
    "General",
    "Keybindings",
    "Automation",
    "NPC Rules",
    "Quest Rules",
    "Safety",
    "Gossip Menu",
    "Profiles & Transfer",
    "Diagnostics & Help",
}

local NPC_ACTION_STATE_LABELS = {
    inherit = "Global",
    on = "Auto",
    off = "Manual",
}
local NPC_ENTRY_STATE_LABELS = {
    inherit = "Follow NPC",
    on = "Auto",
    off = "Skip",
}

local function GetNPCActionStateLabel(state)
    return NPC_ACTION_STATE_LABELS[state] or NPC_ACTION_STATE_LABELS.inherit
end

local function GetNPCEntryStateLabel(state)
    return NPC_ENTRY_STATE_LABELS[state] or NPC_ENTRY_STATE_LABELS.inherit
end

local function SetBackdrop(frame, background, edge, edgeSize, insets)
    frame:SetBackdrop({
        bgFile = background or "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = edge or "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 32,
        edgeSize = edgeSize or 24,
        insets = insets or { left = 8, right = 8, top = 8, bottom = 8 },
    })
    frame:SetBackdropColor(0.05, 0.05, 0.05, 0.94)
end

local function EnsurePrivateTooltip()
    if IF.privateTooltip then
        return IF.privateTooltip
    end

    local tooltip = CreateFrame("Frame", "InteractionFramePrivateTooltip", UIParent)
    tooltip:SetWidth(360)
    tooltip:SetHeight(110)
    tooltip:SetFrameStrata("TOOLTIP")
    tooltip:SetClampedToScreen(true)
    tooltip:EnableMouse(false)
    SetBackdrop(tooltip, "Interface\\Tooltips\\UI-Tooltip-Background", "Interface\\Tooltips\\UI-Tooltip-Border", 16, { left = 5, right = 5, top = 5, bottom = 5 })
    tooltip:SetBackdropColor(0.02, 0.02, 0.02, 0.97)
    tooltip:Hide()

    local title = tooltip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 12, -10)
    title:SetPoint("TOPRIGHT", tooltip, "TOPRIGHT", -12, -10)
    title:SetJustifyH("LEFT")
    title:SetJustifyV("TOP")
    title:SetWordWrap(true)
    tooltip.title = title

    local body = tooltip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -7)
    body:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -7)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    tooltip.body = body

    IF.privateTooltip = tooltip
    return tooltip
end

function IF:HidePrivateTooltip()
    if self.privateTooltip then
        self.privateTooltip:Hide()
        self.privateTooltip.owner = nil
    end
end

function IF:ShowNPCEntryTooltip(row)
    if not row or not row.entryKey or not row.fullEntryName then
        self:HidePrivateTooltip()
        return
    end

    local tooltip = EnsurePrivateTooltip()
    local stateLabel = GetNPCEntryStateLabel(row.entryState or "inherit")
    local stateColor = "|cffcccccc"
    if row.entryState == "on" then
        stateColor = "|cff66dd88"
    elseif row.entryState == "off" then
        stateColor = "|cffff7777"
    end
    local resolvedColor = "|cffffcc55"
    if row.entryResolved == "auto" then resolvedColor = "|cff55dd77" elseif row.entryResolved == "skip" or row.entryResolved == "blocked" then resolvedColor = "|cffff6666" end
    local bodyText = "|cff888888Type:|r |cff66ccee" .. tostring(row.entryKindLabel or "Interaction") .. "|r"
        .. "\n|cff888888Saved choice:|r " .. stateColor .. tostring(stateLabel) .. "|r"
        .. "\n|cff888888Effective result:|r " .. resolvedColor .. tostring(row.entryResolvedLabel or stateLabel) .. "|r"
        .. "\n|cff888888Source:|r |cffaaaaaa" .. tostring(row.entryResolvedSource or "saved choice") .. "|r"
        .. "\n|cff888888Priority:|r |cffffffff" .. tostring(row.entryRank or "?") .. "|r"
    if row.entryIsNew then
        bodyText = bodyText .. "\n|cff66ccffNEW choice|r - its NEW policy is included in the effective result above."
    end

    tooltip.owner = row
    tooltip.title:SetText(tostring(row.fullEntryName))
    tooltip.title:SetTextColor(1.00, 0.82, 0.20)
    tooltip.body:SetText(bodyText)

    local titleHeight = tooltip.title.GetStringHeight and tooltip.title:GetStringHeight() or 18
    local bodyHeight = tooltip.body.GetStringHeight and tooltip.body:GetStringHeight() or 54
    local desired = math.max(92, math.min(220, titleHeight + bodyHeight + 36))
    tooltip:SetHeight(desired)
    tooltip:ClearAllPoints()
    tooltip:SetPoint("TOPLEFT", row, "TOPRIGHT", 10, 8)
    tooltip:Show()
end

function IF:ShowNPCBehaviorWhy(owner)
    local selected = self.GetSelectedNPCIdentity and self:GetSelectedNPCIdentity() or nil
    local rule = selected and self.GetNPCRule and self:GetNPCRule(selected.key) or nil
    local summary = self.GetNPCRuleBehaviorSummary and self:GetNPCRuleBehaviorSummary(selected, rule) or nil
    if not owner or not summary then
        self:HidePrivateTooltip()
        return
    end
    local tooltip = EnsurePrivateTooltip()
    tooltip.owner = owner
    tooltip.title:SetText((selected and tostring(selected.name or "NPC") or "NPC") .. " - Why?")
    tooltip.title:SetTextColor(0.45, 0.85, 1.00)
    local lines = {}
    for index, line in ipairs(summary.why or {}) do
        table.insert(lines, tostring(index) .. ". " .. tostring(line))
    end
    if #lines == 0 then table.insert(lines, "No behavior explanation is available yet.") end
    tooltip.body:SetText(table.concat(lines, "\n"))
    local titleHeight = tooltip.title.GetStringHeight and tooltip.title:GetStringHeight() or 18
    local bodyHeight = tooltip.body.GetStringHeight and tooltip.body:GetStringHeight() or 72
    tooltip:SetHeight(math.max(100, math.min(280, titleHeight + bodyHeight + 38)))
    tooltip:ClearAllPoints()
    tooltip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 4)
    tooltip:Show()
end

local function CreateLabel(parent, text, fontObject, width, height)
    local label = parent:CreateFontString(nil, "OVERLAY", fontObject or "GameFontHighlight")
    label:SetText(text or "")
    if width then
        label:SetWidth(width)
    end
    if height then
        label:SetHeight(height)
    end
    label:SetJustifyH("LEFT")
    label:SetJustifyV("TOP")
    label:SetWordWrap(true)
    return label
end

local function AddText(page, text, height, fontObject, color)
    local label = CreateLabel(page, text, fontObject or "GameFontHighlight", page:GetWidth() - 28, height or 36)
    label:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    if color then
        label:SetTextColor(color[1], color[2], color[3])
    end
    page.cursorY = page.cursorY - (height or 36) - 8
    return label
end

local function AddHeader(page, text)
    local label = AddText(page, text, 24, "GameFontNormalLarge")
    page.cursorY = page.cursorY - 2
    return label
end

local function AddSection(page, text)
    local label = AddText(page, text, 22, "GameFontNormal")
    page.cursorY = page.cursorY - 1
    return label
end

local function AddCheckbox(page, labelText, getValue, setValue, helpText)
    local row = CreateFrame("Frame", nil, page)
    row:SetPoint("TOPLEFT", page, "TOPLEFT", 12, page.cursorY)
    row:SetWidth(page:GetWidth() - 24)
    row:SetHeight(helpText and 52 or 30)

    local check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    check:SetWidth(24)
    check:SetHeight(24)
    check:SetChecked(getValue() and true or false)
    check:SetScript("OnClick", function(self)
        setValue(self:GetChecked() and true or false)
    end)

    local label = CreateLabel(row, labelText, "GameFontNormal", row:GetWidth() - 34, 22)
    label:SetPoint("TOPLEFT", check, "TOPRIGHT", 4, -3)
    label:SetJustifyV("MIDDLE")

    if helpText then
        local help = CreateLabel(row, helpText, "GameFontHighlightSmall", row:GetWidth() - 36, 30)
        help:SetPoint("TOPLEFT", row, "TOPLEFT", 34, -25)
    end

    page.cursorY = page.cursorY - row:GetHeight() - 6
    return check
end

local function AddButton(page, labelText, width, onClick)
    local button = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    button:SetWidth(width or 190)
    button:SetHeight(26)
    button:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    button:SetText(labelText)
    button:SetScript("OnClick", onClick)
    page.cursorY = page.cursorY - 34
    return button
end

local function AddValueButtonRow(page, labelText, buttonText, onClick, helpText)
    local row = CreateFrame("Frame", nil, page)
    row:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    row:SetWidth(page:GetWidth() - 28)
    row:SetHeight(helpText and 52 or 30)

    local label = CreateLabel(row, labelText, "GameFontNormal", 285, 24)
    label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -3)
    label:SetJustifyV("MIDDLE")

    local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    button:SetWidth(150)
    button:SetHeight(25)
    button:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
    button:SetText(buttonText or "")
    button:SetScript("OnClick", onClick)

    if helpText then
        local help = CreateLabel(row, helpText, "GameFontHighlightSmall", row:GetWidth() - 6, 28)
        help:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -27)
    end

    page.cursorY = page.cursorY - row:GetHeight() - 6
    return button
end

local function FinishPage(page)
    page:SetHeight(math.max(120, -page.cursorY + 24))
end

local function EndBindingCapture(button, restoreText)
    if not button then
        return
    end
    button.capturing = false
    button:EnableKeyboard(false)
    if restoreText then
        button:SetText(restoreText)
    end
    IF:SetBindingCaptureActive(false)
end

local function GetBindingForSlot(action, slot)
    if slot == "secondary" and IF.GetSecondaryBinding then
        return IF:GetSecondaryBinding(action)
    end
    return IF:GetBinding(action)
end

local function SetBindingForSlot(action, slot, value)
    if slot == "secondary" and IF.SetSecondaryBinding then
        return IF:SetSecondaryBinding(action, value)
    end
    return IF:SetBinding(action, value)
end

local function ClearBindingForSlot(action, slot)
    return SetBindingForSlot(action, slot, "")
end

local function BeginBindingCapture(button, action, slot)
    if not button then return end
    slot = slot == "secondary" and "secondary" or "primary"

    IF:SetBindingCaptureActive(true)
    button.capturing = true
    button.bindingSlot = slot
    button:SetText("Press a key...")
    button:EnableKeyboard(true)

    button:SetScript("OnKeyDown", function(self, rawKey)
        if not self.capturing then return end

        local key = string.upper(tostring(rawKey or ""))
        if key == "ESCAPE" then
            EndBindingCapture(self, IF:FormatKeyForDisplay(GetBindingForSlot(action, slot)))
            return
        elseif key == "BACKSPACE" or key == "DELETE" then
            ClearBindingForSlot(action, slot)
            EndBindingCapture(self, IF:FormatKeyForDisplay(GetBindingForSlot(action, slot)))
            IF:Print(IF:GetActionLabel(action) .. " " .. slot .. " binding cleared.", true)
            return
        end

        local binding = IF:BuildKeyString(key)
        if not binding then return end

        local ok, reason = SetBindingForSlot(action, slot, binding)
        if ok then
            EndBindingCapture(self, IF:FormatKeyForDisplay(binding))
            IF:Print(IF:GetActionLabel(action) .. " " .. slot .. " binding set to " .. IF:FormatKeyForDisplay(binding) .. ".", true)
        else
            self:SetText("Conflict")
            IF:Print("cannot bind " .. IF:FormatKeyForDisplay(binding) .. ": " .. tostring(reason), true)
        end
    end)
end

local function AddBindingRow(page, action)
    local row = CreateFrame("Frame", nil, page)
    row:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    row:SetWidth(page:GetWidth() - 28)
    row:SetHeight(32)

    local label = CreateLabel(row, IF:GetActionLabel(action), "GameFontNormal", 188, 24)
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    label:SetJustifyV("MIDDLE")

    local primary = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    primary:SetWidth(107)
    primary:SetHeight(25)
    primary:SetPoint("LEFT", row, "LEFT", 195, 0)
    primary:EnableKeyboard(false)
    primary:SetText(IF:FormatKeyForDisplay(IF:GetBinding(action)))
    primary:SetScript("OnClick", function(self) BeginBindingCapture(self, action, "primary") end)

    local secondary = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    secondary:SetWidth(107)
    secondary:SetHeight(25)
    secondary:SetPoint("LEFT", primary, "RIGHT", 5, 0)
    secondary:EnableKeyboard(false)
    secondary:SetText(IF:FormatKeyForDisplay(IF.GetSecondaryBinding and IF:GetSecondaryBinding(action) or ""))
    secondary:SetScript("OnClick", function(self) BeginBindingCapture(self, action, "secondary") end)

    local clearButton = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    clearButton:SetWidth(56)
    clearButton:SetHeight(25)
    clearButton:SetPoint("LEFT", secondary, "RIGHT", 5, 0)
    clearButton:SetText("Clear")
    clearButton:SetScript("OnClick", function()
        if IF.ClearAllBindingsForAction then IF:ClearAllBindingsForAction(action) else IF:ClearBinding(action) end
        IF:RefreshOptions()
    end)

    IF.bindingOptionButtons = IF.bindingOptionButtons or {}
    IF.bindingOptionButtons[action] = { primary = primary, secondary = secondary }

    page.cursorY = page.cursorY - 36
end

local function RefreshColorSwatch(key)
    if not IF.colorSwatches or not IF.colorSwatches[key] then
        return
    end
    local r, g, b = IF:GetAppearanceColor(key)
    IF.colorSwatches[key].colorTexture:SetVertexColor(r, g, b, 1)
end

local function OpenColorPicker(key)
    if not ColorPickerFrame then
        IF:Print("Blizzard color picker is unavailable.", true)
        return
    end

    if HideUIPanel then
        HideUIPanel(ColorPickerFrame)
    else
        ColorPickerFrame:Hide()
    end

    local oldR, oldG, oldB = IF:GetAppearanceColor(key)

    ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ColorPickerFrame.hasOpacity = false
    ColorPickerFrame.opacityFunc = nil
    ColorPickerFrame.func = function()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        IF:SetAppearanceColor(key, r, g, b)
    end
    ColorPickerFrame.cancelFunc = function()
        IF:SetAppearanceColor(key, oldR, oldG, oldB)
    end
    ColorPickerFrame:SetColorRGB(oldR, oldG, oldB)

    if ShowUIPanel then
        ShowUIPanel(ColorPickerFrame)
    else
        ColorPickerFrame:Show()
    end
end

local function AddColorRow(page, labelText, key, helpText)
    local row = CreateFrame("Frame", nil, page)
    row:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    row:SetWidth(page:GetWidth() - 28)
    row:SetHeight(helpText and 54 or 32)

    local label = CreateLabel(row, labelText, "GameFontNormal", 235, 24)
    label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -3)

    local swatch = CreateFrame("Button", nil, row)
    swatch:SetWidth(42)
    swatch:SetHeight(22)
    swatch:SetPoint("TOPLEFT", row, "TOPLEFT", 245, -1)
    swatch:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 8,
        edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    swatch:SetBackdropColor(0.05, 0.05, 0.05, 1)
    local texture = swatch:CreateTexture(nil, "ARTWORK")
    texture:SetPoint("TOPLEFT", swatch, "TOPLEFT", 4, -4)
    texture:SetPoint("BOTTOMRIGHT", swatch, "BOTTOMRIGHT", -4, 4)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    swatch.colorTexture = texture
    swatch:SetScript("OnClick", function()
        OpenColorPicker(key)
    end)

    local reset = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    reset:SetWidth(74)
    reset:SetHeight(24)
    reset:SetPoint("LEFT", swatch, "RIGHT", 7, 0)
    reset:SetText("Reset")
    reset:SetScript("OnClick", function()
        IF:ResetAppearanceColor(key)
    end)

    if helpText then
        local help = CreateLabel(row, helpText, "GameFontHighlightSmall", row:GetWidth() - 6, 26)
        help:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -28)
    end

    IF.colorSwatches = IF.colorSwatches or {}
    IF.colorSwatches[key] = swatch
    RefreshColorSwatch(key)

    page.cursorY = page.cursorY - row:GetHeight() - 6
    return swatch
end

local function AddAppearancePreview(page)
    local preview = CreateFrame("Frame", nil, page)
    preview:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    preview:SetWidth(420)
    preview:SetHeight(44)
    preview:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    preview:SetBackdropColor(0.08, 0.08, 0.08, 0.95)

    local highlight = preview:CreateTexture(nil, "ARTWORK")
    highlight:SetPoint("TOPLEFT", preview, "TOPLEFT", 8, -8)
    highlight:SetWidth(400)
    highlight:SetHeight(28)
    highlight:SetTexture("Interface\\Buttons\\WHITE8X8")
    preview.highlight = highlight

    local text = preview:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("LEFT", preview, "LEFT", 14, 0)
    text:SetText("[F]  Sample interaction option")
    preview.label = text

    IF.appearancePreview = preview
    page.cursorY = page.cursorY - 52
    return preview
end

-- NPC Rules workspace helpers. This page intentionally uses a master-detail layout
-- instead of the generic stacked-form helpers used by the rest of the options window.
local function SetChoiceButtonState(button, active, activeColor)
    if not button or not button.GetFontString then
        return
    end
    local font = button:GetFontString()
    if not font then
        return
    end
    if active then
        local color = activeColor or { 1.0, 0.82, 0.0 }
        font:SetTextColor(color[1], color[2], color[3])
        if button.LockHighlight then button:LockHighlight() end
    else
        font:SetTextColor(1, 1, 1)
        if button.UnlockHighlight then button:UnlockHighlight() end
    end
end

local function CreateNPCWorkspacePanel(parent, width, height)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetWidth(width)
    panel:SetHeight(height)
    panel:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    panel:SetBackdropColor(0.035, 0.035, 0.035, 0.96)
    return panel
end

local function CreateNPCModeButton(parent, text, width, x, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetWidth(width)
    button:SetHeight(24)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -8)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function CreateCompactSearch(parent)
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetWidth(126)
    edit:SetHeight(24)
    edit:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -84)
    edit:SetAutoFocus(false)
    edit:SetText(IF.npcSearchText or "")
    edit:SetScript("OnTextChanged", function(self)
        IF.npcSearchText = self:GetText() or ""
        if IF.RefreshOptions then IF:RefreshOptions() end
    end)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    IF.npcWorkspaceSearch = edit
    return edit
end

local function CreateNPCBrowserRow(parent, index)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetWidth(136)
    button:SetHeight(28)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -116 - ((index - 1) * 30))
    button:SetText("(empty)")
    button:SetScript("OnClick", function(self)
        if self.npcKey and IF.SelectNPCRule then
            IF:SelectNPCRule(self.npcKey)
        end
    end)
    return button
end

local function CreateTriStateRow(parent, y, labelText, action)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(318)
    row:SetHeight(30)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 9, y)

    local label = CreateLabel(row, labelText, "GameFontHighlightSmall", 120, 24)
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    label:SetJustifyV("MIDDLE")

    local states = {
        { value = "inherit", label = "Global" },
        { value = "on", label = "Auto" },
        { value = "off", label = "Manual" },
    }
    row.buttons = {}
    for index, info in ipairs(states) do
        local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        button:SetWidth(index == 1 and 62 or 56)
        button:SetHeight(23)
        if index == 1 then
            button:SetPoint("LEFT", row, "LEFT", 125, 0)
        else
            button:SetPoint("LEFT", row.buttons[index - 1], "RIGHT", 3, 0)
        end
        button:SetText(info.label)
        button:SetScript("OnClick", function()
            local identity = IF.GetSelectedNPCIdentity and IF:GetSelectedNPCIdentity() or nil
            if not identity then return end
            if not IF:GetNPCRule(identity.key) and IF.PromoteSelectedNPCRule then
                IF:PromoteSelectedNPCRule()
            end
            if IF.SetNPCRuleActionState then
                IF:SetNPCRuleActionState(identity.key, action, info.value)
            end
        end)
        row.buttons[index] = button
    end
    row.action = action
    return row
end

local function CreateUnknownPolicyRow(parent, y)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(360)
    row:SetHeight(48)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 9, y)

    local label = CreateLabel(row, "When a NEW option appears", "GameFontHighlightSmall", 145, 22)
    label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
    local help = CreateLabel(row, "Follow NPC uses the matching quest/service behavior above.", "GameFontHighlightSmall", 340, 18)
    help:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -26)
    help:SetTextColor(0.58, 0.64, 0.70)

    local states = {
        { value = "inherit", label = "Follow NPC", width = 78 },
        { value = "manual", label = "Manual", width = 60 },
        { value = "ignore", label = "Ignore", width = 58 },
    }
    row.buttons = {}
    for index, info in ipairs(states) do
        local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        button:SetWidth(info.width)
        button:SetHeight(23)
        if index == 1 then
            button:SetPoint("TOPLEFT", row, "TOPLEFT", 154, 1)
        else
            button:SetPoint("LEFT", row.buttons[index - 1], "RIGHT", 3, 0)
        end
        button:SetText(info.label)
        button:SetScript("OnClick", function()
            local identity = IF.GetSelectedNPCIdentity and IF:GetSelectedNPCIdentity() or nil
            if identity and IF:GetNPCRule(identity.key) and IF.SetNPCRuleUnknownPolicy then
                IF:SetNPCRuleUnknownPolicy(identity.key, info.value)
            end
        end)
        row.buttons[index] = button
    end
    return row
end

function IF:StartNPCMoveFlash(row)
    if not row or not row.moveFlash then return end
    row.flashRemaining = 0.55
    row.moveFlash:SetAlpha(0.50)
    row.moveFlash:Show()

    self.npcMoveFlashActive = self.npcMoveFlashActive or {}
    if not row._ifFlashActive then
        row._ifFlashActive = true
        table.insert(self.npcMoveFlashActive, row)
    end

    if not self.npcMoveFlashDriver then
        self.npcMoveFlashDriver = CreateFrame("Frame", "InteractionFrameNPCMoveFlashDriver", UIParent)
    end
    local driver = self.npcMoveFlashDriver
    driver:SetScript("OnUpdate", function(_, elapsed)
        local active = IF.npcMoveFlashActive or {}
        for index = #active, 1, -1 do
            local item = active[index]
            item.flashRemaining = (item.flashRemaining or 0) - (elapsed or 0)
            if item.flashRemaining <= 0 or not item:IsShown() then
                item.flashRemaining = 0
                item._ifFlashActive = nil
                item.moveFlash:SetAlpha(0)
                item.moveFlash:Hide()
                table.remove(active, index)
            else
                local alpha = math.min(0.50, (item.flashRemaining / 0.55) * 0.50)
                item.moveFlash:SetAlpha(alpha)
            end
        end
        if #active == 0 then
            driver:SetScript("OnUpdate", nil)
        end
    end)
end

local function CreateNPCPriorityRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(292)
    row:SetHeight(42)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * 44))

    local stripe = row:CreateTexture(nil, "BACKGROUND")
    stripe:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    stripe:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    stripe:Hide()
    row.stripe = stripe

    local flash = row:CreateTexture(nil, "BORDER")
    flash:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    flash:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    flash:SetTexture(1.00, 0.72, 0.12, 1.00)
    flash:SetAlpha(0)
    flash:Hide()
    row.moveFlash = flash
    row.flashRemaining = 0

    local rank = CreateLabel(row, tostring(index), "GameFontHighlightSmall", 17, 24)
    rank:SetPoint("LEFT", row, "LEFT", 0, 0)
    rank:SetJustifyH("CENTER")
    row.rank = rank

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetWidth(22)
    icon:SetHeight(22)
    icon:SetPoint("LEFT", row, "LEFT", 20, 0)
    row.icon = icon

    local state = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    state:SetWidth(88)
    state:SetHeight(23)
    state:SetText("Follow NPC")
    state:SetScript("OnClick", function(self)
        local identity = IF.GetSelectedNPCIdentity and IF:GetSelectedNPCIdentity() or nil
        if identity and row.entryKey and IF.CycleNPCEntryState then
            local value = IF:CycleNPCEntryState(identity.key, row.entryKey)
            row.entryState = value
            -- CycleNPCEntryState refreshes the workspace; let that refresh render the
            -- resolved label (for example Follow -> Auto) instead of overwriting it here.
        end
    end)
    row.stateButton = state

    local down = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    down:SetWidth(38)
    down:SetHeight(23)
    down:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    down:SetText("Down")
    down:SetScript("OnClick", function()
        local identity = IF.GetSelectedNPCIdentity and IF:GetSelectedNPCIdentity() or nil
        if identity and row.entryKey and IF.MoveNPCRuleEntry then
            IF.pendingNPCMoveFlashKey = row.entryKey
            IF:MoveNPCRuleEntry(identity.key, row.entryKey, 1)
        end
    end)
    row.downButton = down

    local up = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    up:SetWidth(30)
    up:SetHeight(23)
    up:SetPoint("RIGHT", down, "LEFT", -3, 0)
    up:SetText("Up")
    up:SetScript("OnClick", function()
        local identity = IF.GetSelectedNPCIdentity and IF:GetSelectedNPCIdentity() or nil
        if identity and row.entryKey and IF.MoveNPCRuleEntry then
            IF.pendingNPCMoveFlashKey = row.entryKey
            IF:MoveNPCRuleEntry(identity.key, row.entryKey, -1)
        end
    end)
    row.upButton = up

    state:SetPoint("RIGHT", up, "LEFT", -3, 0)

    local name = CreateLabel(row, "", "GameFontHighlightSmall", nil, 30)
    name:ClearAllPoints()
    name:SetPoint("LEFT", icon, "RIGHT", 5, 0)
    name:SetPoint("RIGHT", state, "LEFT", -5, 0)
    name:SetHeight(30)
    name:SetJustifyV("MIDDLE")
    row.label = name

    -- Private hover target. This intentionally does not use GameTooltip so InteractionFrame
    -- cannot replace or contaminate another addon's/global tooltip state.
    local hover = CreateFrame("Frame", nil, row)
    hover:SetPoint("TOPLEFT", row, "TOPLEFT", 43, 0)
    hover:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -165, 0)
    hover:EnableMouse(true)
    hover:SetScript("OnEnter", function() IF:ShowNPCEntryTooltip(row) end)
    hover:SetScript("OnLeave", function()
        if not IF.privateTooltip or IF.privateTooltip.owner == row then
            IF:HidePrivateTooltip()
        end
    end)
    row.hoverRegion = hover

    row:Hide()
    return row
end

local function CreateWorkspaceCheckbox(parent, x, y, labelText, onClick, labelWidth)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetWidth(24)
    check:SetHeight(24)
    check:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    local label = CreateLabel(parent, labelText, "GameFontHighlightSmall", labelWidth or 250, 22)
    label:SetPoint("LEFT", check, "RIGHT", 2, 0)
    label:SetJustifyV("MIDDLE")
    return check, label
end

local function BuildOverview(page)
    AddHeader(page, "InteractionFrame dashboard")
    AddText(page, "Live status and quick access. This page does not change settings unless you press one of the action buttons below.", 42)

    AddSection(page, "Addon control")
    IF.masterCheckbox = AddCheckbox(page, "Enable InteractionFrame", function()
        return IF:IsEnabled()
    end, function(value)
        IF:SetEnabled(value)
    end, "Stops or resumes InteractionFrame behavior without disabling the addon in Blizzard's AddOns menu. The configuration window remains available while disabled.")

    AddSection(page, "Current status")
    IF.overviewStatusText = AddText(page, "Addon: Enabled", 22, "GameFontNormal")
    IF.overviewProfileText = AddText(page, "Profile: Default", 22, "GameFontHighlightSmall")
    IF.overviewInputText = AddText(page, "Contextual keys: On", 22, "GameFontHighlightSmall")
    IF.overviewAutomationText = AddText(page, "Automation: Off", 22, "GameFontHighlightSmall")
    IF.overviewModifierText = AddText(page, "Automation gate: Hold SHIFT to suppress", 22, "GameFontHighlightSmall")
    IF.overviewContextText = AddText(page, "Interaction: none", 22, "GameFontHighlightSmall")
    IF.overviewNPCText = AddText(page, "NPC: none", 22, "GameFontHighlightSmall")
    IF.overviewVisualText = AddText(page, "Visuals: normal", 22, "GameFontHighlightSmall")

    AddSection(page, "Quick actions")
    IF.overviewPauseButton = AddButton(page, "Pause Automation", 180, function()
        if IF.ToggleInteractionAutomationPause then IF:ToggleInteractionAutomationPause() end
    end)
    IF.overviewDryRunButton = AddButton(page, "Dry Run: Off", 180, function()
        if IF.db and IF.db.automation then
            IF.db.automation.dryRun = not IF.db.automation.dryRun
            if IF.SaveActiveProfile then IF:SaveActiveProfile() end
            IF:RefreshOptions()
        end
    end)
    IF.overviewCurrentNPCButton = AddButton(page, "Current NPC Rules", 180, function()
        if IF.SelectCurrentNPCRule then IF:SelectCurrentNPCRule() end
        IF:SelectOptionsPage("NPC Rules")
    end)
    AddButton(page, "Profiles & Transfer", 180, function()
        IF:SelectOptionsPage("Profiles & Transfer")
    end)

    AddSection(page, "Safety note")
    AddText(page, "Multiple reward choices remain manual. Unknown or unusual gossip layouts remain native. Use General -> Visual compatibility mode if another UI addon or a special frame conflicts with InteractionFrame's overlays.", 60)
    FinishPage(page)
end

local function QueueSectionReset(section)
    IF.pendingSectionReset = section
    if StaticPopup_Show then
        StaticPopup_Show("INTERACTIONFRAME_RESET_SECTION")
    else
        IF:ResetSettingsSection(section)
        IF.pendingSectionReset = nil
    end
end

local function BuildGeneral(page)
    AddHeader(page, "General & recovery")
    AddText(page, "Core preferences plus compatibility and scoped recovery tools. Scoped resets affect only the named area of the active profile.", 48)

    AddSection(page, "General preferences")
    IF.statusMessagesCheckbox = AddCheckbox(page, "Show status messages", function()
        return IF.db.general.showStatusMessages
    end, function(value)
        IF.db.general.showStatusMessages = value
        if IF.SaveActiveProfile then IF:SaveActiveProfile() end
        IF:RefreshOptions()
        IF:Print("status messages " .. (value and "enabled." or "disabled."), true)
    end, "Controls routine addon messages. Explicit diagnostic commands can still print responses.")

    IF.inputEnabledCheckbox = AddCheckbox(page, "Enable contextual interaction keys", function()
        return IF.db.input.enabled
    end, function(value)
        IF.db.input.enabled = value
        if IF.SaveActiveProfile then IF:SaveActiveProfile() end
        IF:MarkBindingsDirty()
    end, "Your InteractionFrame keys temporarily override the same keys only while a supported interaction is open. They are released when the interaction closes or while you are typing.")

    IF.keyLabelsCheckbox = AddCheckbox(page, "Show key labels on standard options", function()
        return IF.db.input.showKeyLabels
    end, function(value)
        IF.db.input.showKeyLabels = value
        if IF.SaveActiveProfile then IF:SaveActiveProfile() end
        IF:RefreshInteractionState(true)
    end, "Displays the assigned InteractionFrame key on recognized standard gossip, quest-list, and reward buttons.")

    IF.feedbackCheckbox = AddCheckbox(page, "Show selection feedback", function()
        return IF.db.input.showSelectionFeedback
    end, function(value)
        IF.db.input.showSelectionFeedback = value
        if IF.SaveActiveProfile then IF:SaveActiveProfile() end
    end, "Briefly flashes the selected standard Blizzard control after a successful manual InteractionFrame key action.")

    AddSection(page, "Compatibility")
    IF.visualCompatibilityCheckbox = AddCheckbox(page, "Visual compatibility mode", function()
        return IF:IsVisualCompatibilityMode()
    end, function(value)
        IF:SetVisualCompatibilityMode(value)
    end, "Hides all InteractionFrame-owned visual overlays: key labels, selection flashes, reward sparkle/value labels, gossip themes, and the utility dock. Manual contextual keys and automation continue to work. Use this for special frames or conflicts with UI skinning addons.")
    IF.visualCompatibilityStatusText = AddText(page, "Visual compatibility: Off", 34, "GameFontHighlightSmall")

    AddSection(page, "Scoped recovery")
    AddText(page, "Reset one area without wiping the rest of the active profile. Each reset asks for confirmation first.", 42)
    AddButton(page, "Reset General", 190, function() QueueSectionReset("general") end)
    AddButton(page, "Reset Keys & Labels", 190, function() QueueSectionReset("input") end)
    AddButton(page, "Reset Automation & Safety", 190, function() QueueSectionReset("automation") end)
    AddButton(page, "Reset NPC Rules", 190, function() QueueSectionReset("npc") end)
    AddButton(page, "Reset Quest Rules", 190, function() QueueSectionReset("quests") end)
    AddButton(page, "Reset Reward Assistance", 190, function() QueueSectionReset("rewards") end)
    AddButton(page, "Reset Appearance & Gossip", 190, function() QueueSectionReset("appearance") end)
    AddButton(page, "Reset Diagnostics", 190, function() QueueSectionReset("diagnostics") end)

    AddText(page, "Full addon reset is still available under Diagnostics & Help. Named profiles are never deleted by a scoped reset.", 42, "GameFontHighlightSmall")
    FinishPage(page)
end

local function BuildKeybindings(page)
    AddHeader(page, "Contextual keybindings")
    AddText(page, "InteractionFrame can use a primary and a secondary key for every contextual action. Bindings become active only while a supported interaction is open, so the same keys remain available to normal action bars elsewhere.", 72)
    AddText(page, "Each row shows Primary then Secondary. Click either binding and press a key. Escape cancels; Delete or Backspace clears that one binding. The Clear button clears both.", 54)
    AddSection(page, "Select options and rewards")
    AddText(page, "Action                                      Primary                 Secondary", 20, "GameFontHighlightSmall")
    for index = 1, 20 do AddBindingRow(page, "option" .. tostring(index)) end
    AddSection(page, "Quest progression")
    AddBindingRow(page, "advance")
    AddText(page, "Reward choices use the same contextual slots as gossip and quest-list entries. Choosing a reward and completing the quest remain separate actions.", 46)
    AddButton(page, "Reset Interaction Keys", 190, function() IF:ResetBindings() end)

    AddSection(page, "Interaction comfort")
    IF.questScrollCheckbox = AddCheckbox(page, "Scroll quest text while the mouse is anywhere over the QuestFrame", function()
        return IF.db.input.scrollQuestText
    end, function(value)
        if IF.SetQuestTextScrolling then IF:SetQuestTextScrolling(value) end
    end, "When enabled, the mouse wheel scrolls the visible quest detail/progress/reward text without requiring the cursor to sit directly on the scrollbar.")

    IF.keyCooldownButton = AddValueButtonRow(page, "Contextual-key debounce", IF.GetInteractionKeyCooldownLabel and IF:GetInteractionKeyCooldownLabel() or "0.20s", function(self)
        if IF.CycleInteractionKeyCooldown then
            IF:CycleInteractionKeyCooldown()
            self:SetText(IF:GetInteractionKeyCooldownLabel())
        end
    end, "Blocks duplicate InteractionFrame key actions for a very short time after a successful click. This helps prevent rapid frame transitions from double-triggering when a key is spammed.")

    AddSection(page, "Custom interaction buttons")
    AddText(page, "For private-server or addon-specific NPC frames, you may register named clickable buttons. Registered buttons are manual-only: contextual option keys can click them, but the automation engine will never do so.", 64, "GameFontHighlightSmall")

    local adapterRow = CreateFrame("Frame", nil, page)
    adapterRow:SetWidth(page:GetWidth() - 28)
    adapterRow:SetHeight(30)
    adapterRow:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    local edit = CreateFrame("EditBox", nil, adapterRow, "InputBoxTemplate")
    edit:SetWidth(255)
    edit:SetHeight(25)
    edit:SetPoint("LEFT", adapterRow, "LEFT", 0, 0)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    IF.customAdapterEdit = edit
    local add = CreateFrame("Button", nil, adapterRow, "UIPanelButtonTemplate")
    add:SetWidth(100)
    add:SetHeight(25)
    add:SetPoint("LEFT", edit, "RIGHT", 6, 0)
    add:SetText("Add by Name")
    add:SetScript("OnClick", function()
        local ok, reason = IF:AddCustomAdapter(edit:GetText() or "")
        if ok then edit:SetText("") else IF:Print(reason or "Could not register button.", true) end
    end)
    local hover = CreateFrame("Button", nil, adapterRow, "UIPanelButtonTemplate")
    hover:SetWidth(100)
    hover:SetHeight(25)
    hover:SetPoint("LEFT", add, "RIGHT", 6, 0)
    hover:SetText("Add Hovered")
    hover:SetScript("OnClick", function() IF:AddHoveredAdapter() end)
    page.cursorY = page.cursorY - 38

    IF.customAdapterSummary = AddText(page, "Registered: none", 72, "GameFontHighlightSmall")
    AddText(page, "Tip: you can also hover a named button and use /if adapter add or /if adapter remove. Use /if adapter list to print the full list.", 42, "GameFontHighlightSmall")
    FinishPage(page)
end

local function BuildPlannedPage(page, pageName, details)
    AddHeader(page, "Planned feature area")
    AddText(page, "This page is reserved for " .. pageName .. ". It is not implemented yet, so there are no active controls here.", 44)
    AddSection(page, "Design direction")
    AddText(page, details, 66)
    AddText(page, "The page will become functional only after its implementation and compatibility tests are complete. No placeholder setting will silently claim to control a feature that does not exist.", 54)
    FinishPage(page)
end

local function CreateGlobalPriorityRow(page, index)
    local row = CreateFrame("Frame", nil, page)
    row:SetWidth(page:GetWidth() - 28)
    row:SetHeight(30)
    row:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)

    local rank = CreateLabel(row, tostring(index), "GameFontHighlightSmall", 28, 22)
    rank:SetPoint("LEFT", row, "LEFT", 0, 0)
    rank:SetJustifyH("CENTER")
    row.rank = rank

    local label = CreateLabel(row, "", "GameFontNormal", 300, 22)
    label:SetPoint("LEFT", row, "LEFT", 35, 0)
    label:SetJustifyV("MIDDLE")
    row.label = label

    local up = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    up:SetWidth(48)
    up:SetHeight(23)
    up:SetPoint("RIGHT", row, "RIGHT", -54, 0)
    up:SetText("Up")
    up:SetScript("OnClick", function()
        if row.priorityKey and IF.MoveGlobalPriority then IF:MoveGlobalPriority(row.priorityKey, -1) end
    end)
    row.upButton = up

    local down = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    down:SetWidth(48)
    down:SetHeight(23)
    down:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    down:SetText("Down")
    down:SetScript("OnClick", function()
        if row.priorityKey and IF.MoveGlobalPriority then IF:MoveGlobalPriority(row.priorityKey, 1) end
    end)
    row.downButton = down

    page.cursorY = page.cursorY - 32
    return row
end

local function BuildAutomation(page)
    AddHeader(page, "Fast interaction automation")
    AddText(page, "Automation is optional and starts disabled. Manual contextual keybindings continue to work independently. Saved NPC rules can override global behavior and can prioritize individual quests or gossip/service entries.", 76)

    IF.automationEnabledCheckbox = AddCheckbox(page, "Enable automation engine", function()
        return IF.db.automation.enabled
    end, function(value)
        IF.db.automation.enabled = value
        IF:RecordAutomationDecision(value and "Automation engine enabled" or "Automation engine disabled")
        IF:RefreshOptions()
    end, "Master switch for automatic actions only. Turning this off does not disable InteractionFrame or its manual keybindings.")

    AddSection(page, "Global defaults")
    IF.autoAcceptCheckbox = AddCheckbox(page, "Automatically accept available quests", function()
        return IF.db.automation.acceptQuests
    end, function(value)
        IF.db.automation.acceptQuests = value
        IF:RefreshOptions()
    end, "Selects available quests and accepts their detail screens. Saved NPC entries can explicitly force an individual quest On or Off.")

    IF.autoTrivialCheckbox = AddCheckbox(page, "Include trivial (low-level) quests in global auto-accept", function()
        return IF.db.automation.acceptTrivialQuests
    end, function(value)
        IF.db.automation.acceptTrivialQuests = value
        if IF.SaveActiveProfile then IF:SaveActiveProfile() end
        IF:RefreshOptions()
    end, "Off by default. Explicit per-quest Auto or a specific saved NPC interaction marked Auto can still opt a trivial quest in deliberately.")

    IF.autoTurnInCheckbox = AddCheckbox(page, "Automatically turn in completed quests", function()
        return IF.db.automation.turnInQuests
    end, function(value)
        IF.db.automation.turnInQuests = value
        IF:RefreshOptions()
    end, "Advances completed quests and submits only zero/one-choice reward screens. Multiple reward choices remain manual.")

    IF.autoGossipCheckbox = AddCheckbox(page, "Automatically select safe gossip/service options", function()
        return IF.db.automation.simpleGossip
    end, function(value)
        IF.db.automation.simpleGossip = value
        IF:RefreshOptions()
    end, "Without a saved NPC rule this remains conservative: only one recognized safe option and no quest entries. Saved NPC priority entries can deliberately automate a chosen option on multi-option NPCs.")

    AddSection(page, "Testing & feedback")
    IF.automationDryRunCheckbox = AddCheckbox(page, "Dry run - decide, but do not click", function()
        return IF.db.automation.dryRun
    end, function(value)
        IF.db.automation.dryRun = value
        IF:RecordAutomationDecision(value and "Dry run enabled: automatic decisions will be previewed without clicking" or "Dry run disabled: eligible automatic decisions can click again", "info", "Automation settings")
        IF:RefreshOptions()
    end, "Runs the complete automation resolver without pressing any NPC or quest buttons. Use /if why or the Diagnostics page to see what would have happened.")

    IF.automationFeedbackCheckbox = AddCheckbox(page, "Show on-screen feedback when automation acts", function()
        return IF.db.automation.showActionFeedback
    end, function(value)
        IF.db.automation.showActionFeedback = value
        IF:RefreshOptions()
    end, "Shows a short InteractionFrame message when an automatic action runs or when Dry Run previews an action. Safety skips stay in Diagnostics instead of spamming the screen.")

    AddText(page, "Decision order: hard safety -> specific saved NPC choice -> Quest Rule -> NPC behavior -> global setting. NEW choices still obey the NPC's new-choice policy. The ordered fallback below decides which eligible interaction type wins when an NPC offers several things at once.", 78, "GameFontHighlightSmall")

    AddSection(page, "Global interaction priority")
    AddText(page, "This is the fallback order for NPCs without a matching saved per-NPC priority choice. Move whole interaction types up or down; this never overrides Never Automate, incomplete quests, missing repeatable requirements, or multiple reward-choice safety.", 70, "GameFontHighlightSmall")
    IF.globalPriorityRows = {}
    local priority = IF.GetGlobalPriority and IF:GetGlobalPriority() or {}
    for index = 1, #priority do
        IF.globalPriorityRows[index] = CreateGlobalPriorityRow(page, index)
    end

    AddSection(page, "Reward assistance")
    IF.vendorHintCheckbox = AddCheckbox(page, "Highlight the highest vendor-value reward", function()
        return IF.db.rewards.highlightBestVendor
    end, function(value)
        IF.db.rewards.highlightBestVendor = value
        IF:RefreshVendorRewardHint(true)
        IF:RefreshOptions()
    end, "Compares cached vendor sell values and marks the most valuable selectable reward. This never selects the reward for you.")

    IF.vendorAnimationCheckbox = AddCheckbox(page, "Animate the best-reward highlight", function()
        return IF.db.rewards.animateBestVendor
    end, function(value)
        IF.db.rewards.animateBestVendor = value
        IF:RefreshVendorRewardHint(false)
        IF:RefreshOptions()
    end, "Uses InteractionFrame-owned additive sparkles around the recommended reward icon. Turn this off for a static glow/border instead.")

    IF.vendorValuesCheckbox = AddCheckbox(page, "Show vendor values on all reward choices", function()
        return IF.db.rewards.showVendorValues
    end, function(value)
        IF.db.rewards.showVendorValues = value
        IF:RefreshVendorRewardHint(true)
        IF:RefreshOptions()
    end, "Displays each selectable reward's cached sell value without changing Blizzard's native selection border or reward text.")

    IF.rewardSpeedButton = AddValueButtonRow(page, "Reward animation speed", IF.GetRewardAnimationSpeedLabel and IF:GetRewardAnimationSpeedLabel() or "Normal", function(self)
        if IF.CycleRewardAnimationSpeed then
            IF:CycleRewardAnimationSpeed()
            self:SetText(IF:GetRewardAnimationSpeedLabel())
        end
    end, "Cycles Slow, Normal, and Fast.")

    IF.rewardIntensityButton = AddValueButtonRow(page, "Reward animation intensity", IF.GetRewardAnimationIntensityLabel and IF:GetRewardAnimationIntensityLabel() or "Normal", function(self)
        if IF.CycleRewardAnimationIntensity then
            IF:CycleRewardAnimationIntensity()
            self:SetText(IF:GetRewardAnimationIntensityLabel())
        end
    end, "Cycles Subtle, Normal, and Strong sparkle size/brightness.")

    IF.automationStatusText = AddText(page, "Automation engine: Off", 26, "GameFontNormal")
    IF.automationDecisionText = AddText(page, "Last decision: none", 54, "GameFontHighlightSmall")
    FinishPage(page)
end

local function BuildNPCRules(page)
    -- NPC Rules 3.0: master-detail behavior editor. The continuous ordered list is
    -- intentionally preserved; the redesign explains effective outcomes instead of
    -- exposing only the raw inheritance controls.
    page:SetHeight(860)
    IF.npcRulesPage = page

    local intro = CreateLabel(page, "Pick an NPC on the left. The right side shows what InteractionFrame will actually do and why.", "GameFontHighlightSmall", 560, 22)
    IF.npcRulesIntro = intro
    intro:SetPoint("TOPLEFT", page, "TOPLEFT", 12, -8)
    intro:SetTextColor(0.72, 0.72, 0.72)

    local browser = CreateNPCWorkspacePanel(page, 154, 720)
    browser:SetPoint("TOPLEFT", page, "TOPLEFT", 8, -36)
    IF.npcWorkspaceBrowser = browser

    local editor = CreateNPCWorkspacePanel(page, 336, 720)
    editor:SetPoint("TOPLEFT", browser, "TOPRIGHT", 8, 0)
    IF.npcWorkspaceEditor = editor

    IF.npcCurrentButton = CreateFrame("Button", nil, browser, "UIPanelButtonTemplate")
    IF.npcCurrentButton:SetWidth(136)
    IF.npcCurrentButton:SetHeight(28)
    IF.npcCurrentButton:SetPoint("TOPLEFT", browser, "TOPLEFT", 8, -8)
    IF.npcCurrentButton:SetText("Current: none")
    IF.npcCurrentButton:SetScript("OnClick", function() if IF.SelectCurrentNPCRule then IF:SelectCurrentNPCRule() end end)

    IF.npcBrowserMode = IF.npcBrowserMode or "saved"
    IF.npcSavedModeButton = CreateNPCModeButton(browser, "Saved", 66, 8, function() IF.npcBrowserMode = "saved" IF:RefreshOptions() end)
    IF.npcSavedModeButton:ClearAllPoints(); IF.npcSavedModeButton:SetPoint("TOPLEFT", browser, "TOPLEFT", 8, -40)
    IF.npcRecentModeButton = CreateNPCModeButton(browser, "Recent", 66, 78, function() IF.npcBrowserMode = "recent" IF:RefreshOptions() end)
    IF.npcRecentModeButton:ClearAllPoints(); IF.npcRecentModeButton:SetPoint("TOPLEFT", browser, "TOPLEFT", 78, -40)

    local searchLabel = CreateLabel(browser, "Search", "GameFontHighlightSmall", 126, 18)
    searchLabel:SetPoint("TOPLEFT", browser, "TOPLEFT", 10, -66); searchLabel:SetTextColor(0.68, 0.68, 0.68)
    CreateCompactSearch(browser)
    IF.npcBrowserRows = {}
    for index = 1, 18 do IF.npcBrowserRows[index] = CreateNPCBrowserRow(browser, index) end

    IF.npcEditorName = CreateLabel(editor, "No NPC selected", "GameFontNormalLarge", 310, 24)
    IF.npcEditorName:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -10)
    IF.npcEditorStatus = CreateLabel(editor, "Choose Current, Saved, or Recent on the left.", "GameFontHighlightSmall", 310, 34)
    IF.npcEditorStatus:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -36)

    IF.npcSaveButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    IF.npcSaveButton:SetWidth(110); IF.npcSaveButton:SetHeight(24); IF.npcSaveButton:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -74)
    IF.npcSaveButton:SetText("Save NPC")
    IF.npcSaveButton:SetScript("OnClick", function() if IF.PromoteSelectedNPCRule then IF:PromoteSelectedNPCRule() end end)

    IF.npcDeleteButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    IF.npcDeleteButton:SetWidth(86); IF.npcDeleteButton:SetHeight(24); IF.npcDeleteButton:SetPoint("LEFT", IF.npcSaveButton, "RIGHT", 5, 0)
    IF.npcDeleteButton:SetText("Forget")
    IF.npcDeleteButton:SetScript("OnClick", function()
        local identity = IF.GetSelectedNPCIdentity and IF:GetSelectedNPCIdentity() or nil
        if identity and IF:GetNPCRule(identity.key) then IF.pendingRuleDeleteKey = identity.key StaticPopup_Show("INTERACTIONFRAME_DELETE_NPC_RULE") end
    end)

    IF.npcRuleActiveCheckbox, IF.npcRuleActiveLabel = CreateWorkspaceCheckbox(editor, 213, -74, "Rule active", function(value)
        local identity = IF.GetSelectedNPCIdentity and IF:GetSelectedNPCIdentity() or nil
        if not identity then return end
        if not IF:GetNPCRule(identity.key) and IF.PromoteSelectedNPCRule then IF:PromoteSelectedNPCRule() end
        if IF.SetNPCRuleEnabled then IF:SetNPCRuleEnabled(identity.key, value) end
    end, 86)

    -- Effective behavior card: the first thing users should read after choosing an NPC.
    local effective = CreateNPCWorkspacePanel(editor, 316, 108)
    effective:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -108)
    IF.npcEffectivePanel = effective
    local effectiveTitle = CreateLabel(effective, "EFFECTIVE BEHAVIOR", "GameFontNormal", 190, 20)
    effectiveTitle:SetPoint("TOPLEFT", effective, "TOPLEFT", 9, -8)
    IF.npcEffectiveHeadline = CreateLabel(effective, "Save this NPC to preview its behavior.", "GameFontNormal", 275, 22)
    IF.npcEffectiveHeadline:SetPoint("TOPLEFT", effective, "TOPLEFT", 9, -29)
    IF.npcEffectiveDetails = CreateLabel(effective, "Accept: -   Turn in: -   Gossip/services: -\nNEW options: -", "GameFontHighlightSmall", 292, 40)
    IF.npcEffectiveDetails:SetPoint("TOPLEFT", effective, "TOPLEFT", 9, -54)
    IF.npcEffectiveDetails:SetTextColor(0.72, 0.72, 0.72)
    IF.npcWhyButton = CreateFrame("Button", nil, effective, "UIPanelButtonTemplate")
    IF.npcWhyButton:SetWidth(52); IF.npcWhyButton:SetHeight(22); IF.npcWhyButton:SetPoint("TOPRIGHT", effective, "TOPRIGHT", -7, -6)
    IF.npcWhyButton:SetText("Why?")
    IF.npcWhyButton:SetScript("OnEnter", function(self) IF:ShowNPCBehaviorWhy(self) end)
    IF.npcWhyButton:SetScript("OnLeave", function(self) if IF.privateTooltip and IF.privateTooltip.owner == self then IF:HidePrivateTooltip() end end)

    local behaviorTitle = CreateLabel(editor, "BEHAVIOR", "GameFontNormal", 310, 20)
    behaviorTitle:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -226)
    local legend = CreateLabel(editor, "Global follows Automation. Auto acts. Manual leaves the choice to you.", "GameFontHighlightSmall", 330, 22)
    legend:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -246); legend:SetTextColor(0.60, 0.64, 0.68)

    IF.npcWorkspaceActionRows = {}
    local actionLabels = { acceptQuests = "Accept quests", turnInQuests = "Turn in quests", simpleGossip = "Gossip/services" }
    local actionOrder = { "acceptQuests", "turnInQuests", "simpleGossip" }
    for index, action in ipairs(actionOrder) do IF.npcWorkspaceActionRows[action] = CreateTriStateRow(editor, -274 - ((index - 1) * 31), actionLabels[action], action) end
    IF.npcUnknownPolicyRow = CreateUnknownPolicyRow(editor, -370)

    local interactionsTitle = CreateLabel(editor, "PRIORITY & INTERACTIONS", "GameFontNormal", 220, 20)
    IF.npcInteractionsTitle = interactionsTitle; interactionsTitle:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -426)
    IF.npcEntrySummary = CreateLabel(editor, "Save this NPC to remember its choices.", "GameFontHighlightSmall", 150, 20)
    IF.npcEntrySummary:SetPoint("TOPRIGHT", editor, "TOPRIGHT", -10, -426); IF.npcEntrySummary:SetJustifyH("RIGHT"); IF.npcEntrySummary:SetTextColor(0.65,0.65,0.65)
    IF.npcEntryHelp = CreateLabel(editor, "Top to bottom = priority. Each row shows its resolved result, not just the stored choice.", "GameFontHighlightSmall", 306, 18)
    IF.npcEntryHelp:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -445); IF.npcEntryHelp:SetTextColor(0.58,0.58,0.58)

    IF.npcPriorityScrollFrame = CreateFrame("ScrollFrame", "InteractionFrameNPCPriorityScrollFrame", editor, "UIPanelScrollFrameTemplate")
    IF.npcPriorityScrollFrame:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -465)
    IF.npcPriorityScrollFrame:SetPoint("BOTTOMRIGHT", editor, "BOTTOMRIGHT", -30, 45)
    IF.npcPriorityScrollFrame:EnableMouseWheel(true)
    IF.npcPriorityScrollFrame:SetScript("OnMouseWheel", function(self, delta)
        IF:HidePrivateTooltip()
        local current = self:GetVerticalScroll() or 0
        local maximum = self.GetVerticalScrollRange and self:GetVerticalScrollRange() or 0
        local nextValue = current - (delta * 44); if nextValue < 0 then nextValue = 0 end; if nextValue > maximum then nextValue = maximum end
        self:SetVerticalScroll(nextValue)
    end)
    IF.npcPriorityScrollChild = CreateFrame("Frame", nil, IF.npcPriorityScrollFrame)
    IF.npcPriorityScrollChild:SetWidth(292); IF.npcPriorityScrollChild:SetHeight(1); IF.npcPriorityScrollFrame:SetScrollChild(IF.npcPriorityScrollChild)
    IF.npcWorkspaceEntryRows = {}

    IF.npcReviewButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    IF.npcReviewButton:SetWidth(92); IF.npcReviewButton:SetHeight(23); IF.npcReviewButton:SetPoint("BOTTOMLEFT", editor, "BOTTOMLEFT", 9, 10); IF.npcReviewButton:SetText("Review NEW")
    IF.npcReviewButton:SetScript("OnClick", function()
        local identity = IF:GetSelectedNPCIdentity(); if not identity then return end
        local entries = IF.GetOrderedNPCRuleEntries and IF:GetOrderedNPCRuleEntries(identity.key) or {}
        for index, entry in ipairs(entries) do
            if entry.new then
                IF.pendingNPCMoveFlashKey = entry.key
                if IF.npcPriorityScrollFrame then IF.npcPriorityScrollFrame:SetVerticalScroll(math.max(0, (index - 1) * 44)) end
                IF:RefreshOptions(); break
            end
        end
    end)
    IF.npcAcceptNewButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    IF.npcAcceptNewButton:SetWidth(92); IF.npcAcceptNewButton:SetHeight(23); IF.npcAcceptNewButton:SetPoint("LEFT", IF.npcReviewButton, "RIGHT", 5, 0); IF.npcAcceptNewButton:SetText("Accept NEW")
    IF.npcAcceptNewButton:SetScript("OnClick", function()
        local identity = IF:GetSelectedNPCIdentity(); if identity and IF.MarkNPCRuleEntriesReviewed then IF:MarkNPCRuleEntriesReviewed(identity.key) end
    end)
    IF.npcResetEntriesButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    IF.npcResetEntriesButton:SetWidth(92); IF.npcResetEntriesButton:SetHeight(23); IF.npcResetEntriesButton:SetPoint("LEFT", IF.npcAcceptNewButton, "RIGHT", 5, 0); IF.npcResetEntriesButton:SetText("Reset Choices")
    IF.npcResetEntriesButton:SetScript("OnClick", function() local identity = IF:GetSelectedNPCIdentity(); if identity and IF.ResetNPCRuleEntries then IF:ResetNPCRuleEntries(identity.key) end end)

    local defaults = CreateNPCWorkspacePanel(page, 498, 88)
    defaults:SetPoint("TOPLEFT", page, "TOPLEFT", 8, -766); IF.npcWorkspaceDefaults = defaults
    IF.autoSaveNPCCheckbox, IF.autoSaveNPCLabel = CreateWorkspaceCheckbox(defaults, 7, -15, "Auto-save NPCs", function(value) if IF.SetAutoSaveNPCs then IF:SetAutoSaveNPCs(value) end end, 100)
    local defaultLabel = CreateLabel(defaults, "Default for newly saved NPCs", "GameFontHighlightSmall", 150, 22)
    defaultLabel:SetPoint("TOPLEFT", defaults, "TOPLEFT", 142, -18)
    IF.npcDefaultUnknownButtons = {}
    local defaultPolicies = { { value="inherit", label="Follow NPC", width=74 }, { value="manual", label="Manual", width=58 }, { value="ignore", label="Ignore", width=54 } }
    for index, info in ipairs(defaultPolicies) do
        local button = CreateFrame("Button", nil, defaults, "UIPanelButtonTemplate"); button:SetWidth(info.width); button:SetHeight(23)
        if index == 1 then button:SetPoint("TOPLEFT", defaults, "TOPLEFT", 296, -15) else button:SetPoint("LEFT", IF.npcDefaultUnknownButtons[index-1], "RIGHT", 3, 0) end
        button:SetText(info.label); button:SetScript("OnClick", function() if IF.SetDefaultUnknownPolicy then IF:SetDefaultUnknownPolicy(info.value) end end)
        IF.npcDefaultUnknownButtons[index] = button
    end
    IF.npcAlternatingRowsCheckbox, IF.npcAlternatingRowsLabel = CreateWorkspaceCheckbox(defaults, 7, -49, "Alternating row backgrounds", function(value) IF.db.npcRules.alternatingRows=value if IF.SaveActiveProfile then IF:SaveActiveProfile() end IF:RefreshOptions() end, 145)
    IF.npcMoveFlashCheckbox, IF.npcMoveFlashLabel = CreateWorkspaceCheckbox(defaults, 190, -49, "Flash row after move", function(value) IF.db.npcRules.moveFlash=value if IF.SaveActiveProfile then IF:SaveActiveProfile() end IF:RefreshOptions() end, 125)
end

local function CreateQuestBrowserRow(parent, index)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetWidth(145)
    button:SetHeight(28)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((index - 1) * 30))
    button:SetText("(empty)")
    button:SetScript("OnClick", function(self)
        if self.questKey and IF.SelectQuestRule then IF:SelectQuestRule(self.questKey) end
    end)
    button:Hide()
    return button
end

local function CreateQuestBehaviorRow(parent, y, labelText, action)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(286)
    row:SetHeight(32)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, y)
    local label = CreateLabel(row, labelText, "GameFontHighlightSmall", 82, 24)
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    label:SetJustifyV("MIDDLE")
    local states = {
        { value = "inherit", label = "Global" },
        { value = "on", label = "Auto" },
        { value = "off", label = "Manual" },
    }
    row.buttons = {}
    for index, info in ipairs(states) do
        local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        button:SetWidth(index == 1 and 62 or 58)
        button:SetHeight(23)
        if index == 1 then button:SetPoint("LEFT", row, "LEFT", 90, 0)
        else button:SetPoint("LEFT", row.buttons[index - 1], "RIGHT", 3, 0) end
        button:SetText(info.label)
        button:SetScript("OnClick", function()
            local identity = IF.GetSelectedQuestIdentity and IF:GetSelectedQuestIdentity() or nil
            if not identity then return end
            if IF.SetQuestRuleState then IF:SetQuestRuleState(identity.title, action, info.value) end
        end)
        row.buttons[index] = button
    end
    row.action = action
    return row
end

local function BuildQuestRules(page)
    page:SetHeight(690)
    local intro = CreateLabel(page, "Quest rules follow a quest wherever it appears. They sit between a specific NPC choice and that NPC's broad behavior.", "GameFontHighlightSmall", 480, 30)
    intro:SetPoint("TOPLEFT", page, "TOPLEFT", 12, -8)
    intro:SetTextColor(0.72, 0.72, 0.72)

    local browser = CreateNPCWorkspacePanel(page, 176, 612)
    browser:SetPoint("TOPLEFT", page, "TOPLEFT", 8, -45)
    IF.questWorkspaceBrowser = browser
    local editor = CreateNPCWorkspacePanel(page, 314, 612)
    editor:SetPoint("TOPLEFT", browser, "TOPRIGHT", 8, 0)
    IF.questWorkspaceEditor = editor

    IF.questCurrentButton = CreateFrame("Button", nil, browser, "UIPanelButtonTemplate")
    IF.questCurrentButton:SetWidth(158)
    IF.questCurrentButton:SetHeight(28)
    IF.questCurrentButton:SetPoint("TOPLEFT", browser, "TOPLEFT", 8, -8)
    IF.questCurrentButton:SetText("Current: none")
    IF.questCurrentButton:SetScript("OnClick", function() if IF.SelectCurrentQuestRule then IF:SelectCurrentQuestRule() end end)

    IF.questBrowserMode = IF.questBrowserMode or "saved"
    IF.questSavedModeButton = CreateFrame("Button", nil, browser, "UIPanelButtonTemplate")
    IF.questSavedModeButton:SetWidth(76); IF.questSavedModeButton:SetHeight(24)
    IF.questSavedModeButton:SetPoint("TOPLEFT", browser, "TOPLEFT", 8, -42)
    IF.questSavedModeButton:SetText("Saved")
    IF.questSavedModeButton:SetScript("OnClick", function() IF.questBrowserMode = "saved"; IF:RefreshOptions() end)
    IF.questRecentModeButton = CreateFrame("Button", nil, browser, "UIPanelButtonTemplate")
    IF.questRecentModeButton:SetWidth(76); IF.questRecentModeButton:SetHeight(24)
    IF.questRecentModeButton:SetPoint("LEFT", IF.questSavedModeButton, "RIGHT", 5, 0)
    IF.questRecentModeButton:SetText("Recent")
    IF.questRecentModeButton:SetScript("OnClick", function() IF.questBrowserMode = "recent"; IF:RefreshOptions() end)

    local search = CreateFrame("EditBox", nil, browser, "InputBoxTemplate")
    search:SetWidth(150); search:SetHeight(24); search:SetPoint("TOPLEFT", browser, "TOPLEFT", 10, -75)
    search:SetAutoFocus(false); search:SetText(IF.questSearchText or "")
    search:SetScript("OnTextChanged", function(self) IF.questSearchText = self:GetText() or ""; IF:RefreshOptions() end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    IF.questSearchEdit = search

    local listFrame = CreateFrame("ScrollFrame", "InteractionFrameQuestRuleListScrollFrame", browser, "UIPanelScrollFrameTemplate")
    listFrame:SetPoint("TOPLEFT", browser, "TOPLEFT", 8, -108)
    listFrame:SetWidth(158); listFrame:SetHeight(492)
    local child = CreateFrame("Frame", nil, listFrame)
    child:SetWidth(145); child:SetHeight(1)
    listFrame:SetScrollChild(child)
    IF.questListScrollFrame = listFrame; IF.questListScrollChild = child; IF.questBrowserRows = {}

    IF.questEditorName = CreateLabel(editor, "No quest selected", "GameFontNormalLarge", 292, 28)
    IF.questEditorName:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -10)
    IF.questEditorStatus = CreateLabel(editor, "Choose Saved or Recent on the left.", "GameFontHighlightSmall", 292, 40)
    IF.questEditorStatus:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -40)

    IF.questSaveButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    IF.questSaveButton:SetWidth(112); IF.questSaveButton:SetHeight(25); IF.questSaveButton:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -86)
    IF.questSaveButton:SetText("Save Quest Rule")
    IF.questSaveButton:SetScript("OnClick", function()
        local id = IF:GetSelectedQuestIdentity()
        if id and IF.GetOrCreateQuestRule then IF:GetOrCreateQuestRule(id.title); IF:RefreshOptions() end
    end)
    IF.questForgetButton = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    IF.questForgetButton:SetWidth(82); IF.questForgetButton:SetHeight(25); IF.questForgetButton:SetPoint("LEFT", IF.questSaveButton, "RIGHT", 5, 0)
    IF.questForgetButton:SetText("Forget")
    IF.questForgetButton:SetScript("OnClick", function()
        local id = IF:GetSelectedQuestIdentity()
        if id and IF:GetQuestRule(id.title) then IF.pendingQuestDeleteTitle = id.title; StaticPopup_Show("INTERACTIONFRAME_DELETE_QUEST_RULE") end
    end)

    IF.questExcludedCheckbox, IF.questExcludedLabel = CreateWorkspaceCheckbox(editor, 205, -86, "Never automate", function(value)
        local id = IF:GetSelectedQuestIdentity(); if id then IF:SetQuestRuleExcluded(id.title, value) end
    end, 94)

    local behavior = CreateLabel(editor, "QUEST BEHAVIOR", "GameFontNormal", 290, 20)
    behavior:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -132)
    IF.questBehaviorRows = {
        acceptQuests = CreateQuestBehaviorRow(editor, -158, "Accept", "acceptQuests"),
        turnInQuests = CreateQuestBehaviorRow(editor, -194, "Turn in", "turnInQuests"),
    }

    local reqTitle = CreateLabel(editor, "LEARNED REQUIREMENTS", "GameFontNormal", 290, 20)
    reqTitle:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -244)
    IF.questRequirementText = CreateLabel(editor, "No learned repeatable-quest requirements.", "GameFontHighlightSmall", 292, 86)
    IF.questRequirementText:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -270)
    IF.questRequirementText:SetWordWrap(true)

    local precedence = CreateLabel(editor, "HOW THIS FITS", "GameFontNormal", 290, 20)
    precedence:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -372)
    local help = CreateLabel(editor, "Never Automate is a hard safety block. Otherwise: a specific saved NPC choice wins first, then this Quest Rule, then the NPC-wide behavior, then the global Automation defaults. Learned item/money requirements are checked before any of those can act.", "GameFontHighlightSmall", 292, 120)
    help:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -398)
    help:SetWordWrap(true)
end

local function BuildSafety(page)
    AddHeader(page, "Automation safety")
    AddText(page, "Safety gates apply before normal automation choices. Manual contextual keybindings remain available even when automation is blocked.", 54)

    AddSection(page, "Automation modifier")
    IF.modifierModeButton = AddValueButtonRow(page, "Modifier behavior", IF.GetAutomationModifierModeLabel and IF:GetAutomationModifierModeLabel() or "Hold to Suppress", function(self)
        if IF.CycleAutomationModifierMode then
            IF:CycleAutomationModifierMode()
            self:SetText(IF:GetAutomationModifierModeLabel())
        end
    end, "No Modifier: automation follows its rules normally. Hold to Suppress: automation normally runs, but holding the modifier blocks it. Hold to Activate: automation stays manual unless you hold the modifier.")

    IF.modifierKeyButton = AddValueButtonRow(page, "Modifier key", IF.GetAutomationModifierKey and IF:GetAutomationModifierKey() or "SHIFT", function(self)
        if IF.CycleAutomationModifierKey then
            IF:CycleAutomationModifierKey()
            self:SetText(IF:GetAutomationModifierKey())
        end
    end, "Cycles Shift, Ctrl, and Alt. This key gates automation only; it does not disable manual InteractionFrame contextual keys.")
    IF.safetyStatusText = AddText(page, "Hold SHIFT to suppress", 32, "GameFontNormal")

    AddSection(page, "Never Automate NPCs")
    AddText(page, "Use this for NPCs you never want InteractionFrame to automate, even if a saved NPC entry or Quest Rule says Auto. The list is yours; InteractionFrame does not copy another addon's blacklist.", 64, "GameFontHighlightSmall")
    IF.excludeCurrentNPCButton = AddButton(page, "Block Current NPC", 190, function()
        if not IF.currentNPC then IF:Print("talk to an NPC first.", true); return end
        local excluded = IF:IsNPCExcluded(IF.currentNPC)
        IF:SetNPCExcluded(IF.currentNPC, not excluded)
        IF:Print((not excluded and "Never Automate enabled for " or "Never Automate removed from ") .. tostring(IF.currentNPC.name or "NPC") .. ".", true)
    end)
    IF.excludedNPCSummary = AddText(page, "Blocked NPCs: none", 90, "GameFontHighlightSmall")

    AddSection(page, "Protected decisions")
    AddText(page, "Multiple quest rewards remain manual. Reward Assistance may recommend a reward, but it never selects among multiple choices.", 44)
    AddText(page, "Incomplete quests and repeatable quests with missing learned item/money requirements are blocked. Trivial quests follow the dedicated Automation option unless explicitly opted in by a saved quest or NPC choice.", 58)
    AddText(page, "Unknown service types and ambiguous multi-option service menus remain manual unless you deliberately saved the exact NPC interaction. Custom adapter buttons are manual-only and are never part of automation.", 60)
    AddText(page, "The gossip utility dock can also pause automation temporarily. That runtime pause changes no saved rules and resets on reload.", 42)
    FinishPage(page)
end

local function BuildGossip(page)
    AddHeader(page, "Gossip menu")
    AddText(page, "Blizzard Native remains the default. InteractionFrame's optional theme is an overlay only: it does not replace Blizzard quest/gossip text, icons, status colors, or button textures.", 58)

    AddSection(page, "Utility dock")
    IF.gossipDockCheckbox = AddCheckbox(page, "Show utility buttons on standard gossip menus", function()
        return IF.db.gossip and IF.db.gossip.utilityDock
    end, function(value)
        if IF.SetGossipUtilityDockEnabled then IF:SetGossipUtilityDockEnabled(value) end
    end, "Adds NPC Rules, Pause Auto, and Options beside recognized standard gossip menus. The dock stays outside Blizzard's content area.")

    IF.gossipDockSideButton = AddValueButtonRow(page, "Utility dock position", IF.GetGossipDockSideLabel and IF:GetGossipDockSideLabel() or "Right side", function(self)
        if IF.CycleGossipDockSide then
            IF:CycleGossipDockSide()
            self:SetText(IF:GetGossipDockSideLabel())
        end
    end, "Choose which side of the Blizzard GossipFrame the utility dock uses.")

    AddSection(page, "Optional theme")
    IF.gossipThemeButton = AddValueButtonRow(page, "Gossip overlay theme", IF.GetGossipThemeLabel and IF:GetGossipThemeLabel() or "Blizzard Native", function(self)
        if IF.CycleGossipTheme then
            local theme = IF:CycleGossipTheme()
            self:SetText(IF:GetGossipThemeLabel(theme))
        end
    end, "Cycles Blizzard Native, Accent Border, Dark Accent, and High Contrast. Only InteractionFrame's overlay changes; native quest/status visuals remain untouched.")
    AddColorRow(page, "Theme accent color", "themeAccentColor", "Colors the optional gossip overlay border and the InteractionFrame utility dock. Purple is the default accent.")

    AddSection(page, "Interaction feedback colors")
    AddColorRow(page, "Key-label color", "labelColor", "Changes the [key] labels shown on recognized gossip entries, quest-list entries, and reward choices.")
    AddColorRow(page, "Selection/highlight color", "highlightColor", "Changes InteractionFrame's brief click-feedback flash plus the optional best-vendor glow/sparkle effect. Blizzard's own selected-reward border remains untouched.")
    AddAppearancePreview(page)

    AddSection(page, "Special-menu protection")
    AddText(page, "Enhancements appear only when InteractionFrame recognizes the normal Wrath GossipFrame greeting layout and standard GossipTitleButton entries. Unknown or unusual layouts receive no theme overlay and no utility dock.", 70)
    FinishPage(page)
end

local function BuildProfiles(page)
    AddHeader(page, "Profiles & Transfer")
    AddText(page, "Profiles keep complete InteractionFrame behavior setups together: keybindings, automation, NPC rules, reward assistance, appearance, gossip enhancements, safety, and diagnostics. The master addon Enable/Disable switch is global and does not change when you switch profiles.", 78)

    AddSection(page, "Profiles")
    IF.profileActiveStatus = AddText(page, "Active profile: Default", 24, "GameFontNormal")

    local workspace = CreateNPCWorkspacePanel(page, 482, 246)
    workspace:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    IF.profileWorkspace = workspace

    local listTitle = CreateLabel(workspace, "Saved profiles", "GameFontNormal", 180, 22)
    listTitle:SetPoint("TOPLEFT", workspace, "TOPLEFT", 10, -10)

    local listFrame = CreateFrame("ScrollFrame", "InteractionFrameProfileListScrollFrame", workspace, "UIPanelScrollFrameTemplate")
    listFrame:SetPoint("TOPLEFT", workspace, "TOPLEFT", 8, -35)
    listFrame:SetWidth(192)
    listFrame:SetHeight(198)
    IF.profileListScrollFrame = listFrame

    local listChild = CreateFrame("Frame", nil, listFrame)
    listChild:SetWidth(166)
    listChild:SetHeight(1)
    listFrame:SetScrollChild(listChild)
    IF.profileListScrollChild = listChild
    IF.profileListRows = {}

    local divider = workspace:CreateTexture(nil, "ARTWORK")
    divider:SetWidth(1)
    divider:SetHeight(218)
    divider:SetPoint("TOPLEFT", workspace, "TOPLEFT", 214, -14)
    divider:SetTexture("Interface\\Buttons\\WHITE8X8")
    divider:SetVertexColor(0.35, 0.35, 0.35, 0.7)

    local selectedTitle = CreateLabel(workspace, "Selected profile", "GameFontNormal", 240, 22)
    selectedTitle:SetPoint("TOPLEFT", workspace, "TOPLEFT", 228, -10)
    IF.profileSelectedStatus = CreateLabel(workspace, "Default", "GameFontHighlight", 238, 36)
    IF.profileSelectedStatus:SetPoint("TOPLEFT", selectedTitle, "BOTTOMLEFT", 0, -3)

    local switchButton = CreateFrame("Button", nil, workspace, "UIPanelButtonTemplate")
    switchButton:SetWidth(116)
    switchButton:SetHeight(26)
    switchButton:SetPoint("TOPLEFT", workspace, "TOPLEFT", 228, -63)
    switchButton:SetText("Switch to Selected")
    switchButton:SetScript("OnClick", function()
        local name = IF.profileUISelectedName
        if not name then return end
        local ok, err = IF:SwitchProfile(name)
        if not ok then IF:Print(err or "Could not switch profiles.", true) end
    end)
    IF.profileSwitchButton = switchButton

    local resetButton = CreateFrame("Button", nil, workspace, "UIPanelButtonTemplate")
    resetButton:SetWidth(108)
    resetButton:SetHeight(26)
    resetButton:SetPoint("LEFT", switchButton, "RIGHT", 5, 0)
    resetButton:SetText("Reset Selected")
    resetButton:SetScript("OnClick", function()
        local name = IF.profileUISelectedName
        if not name then return end
        IF.pendingProfileResetName = name
        if StaticPopup_Show then
            StaticPopup_Show("INTERACTIONFRAME_RESET_PROFILE")
        end
    end)
    IF.profileResetButton = resetButton

    local nameLabel = CreateLabel(workspace, "Name for New / Duplicate / Rename", "GameFontHighlightSmall", 240, 20)
    nameLabel:SetPoint("TOPLEFT", workspace, "TOPLEFT", 228, -103)
    local nameEdit = CreateFrame("EditBox", nil, workspace, "InputBoxTemplate")
    nameEdit:SetWidth(226)
    nameEdit:SetHeight(26)
    nameEdit:SetPoint("TOPLEFT", workspace, "TOPLEFT", 228, -124)
    nameEdit:SetAutoFocus(false)
    nameEdit:SetMaxLetters(40)
    nameEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    nameEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    IF.profileNameEdit = nameEdit

    local newButton = CreateFrame("Button", nil, workspace, "UIPanelButtonTemplate")
    newButton:SetWidth(72)
    newButton:SetHeight(25)
    newButton:SetPoint("TOPLEFT", workspace, "TOPLEFT", 228, -157)
    newButton:SetText("New")
    newButton:SetScript("OnClick", function()
        local ok, result = IF:CreateProfile(IF.profileNameEdit:GetText(), IF:GetActiveProfileName())
        if not ok then IF:Print(result or "Could not create profile.", true) else IF.profileNameEdit:SetText("") end
    end)

    local duplicateButton = CreateFrame("Button", nil, workspace, "UIPanelButtonTemplate")
    duplicateButton:SetWidth(82)
    duplicateButton:SetHeight(25)
    duplicateButton:SetPoint("LEFT", newButton, "RIGHT", 4, 0)
    duplicateButton:SetText("Duplicate")
    duplicateButton:SetScript("OnClick", function()
        local source = IF.profileUISelectedName or IF:GetActiveProfileName()
        local ok, result = IF:CreateProfile(IF.profileNameEdit:GetText(), source)
        if not ok then IF:Print(result or "Could not duplicate profile.", true) else IF.profileNameEdit:SetText("") end
    end)

    local renameButton = CreateFrame("Button", nil, workspace, "UIPanelButtonTemplate")
    renameButton:SetWidth(72)
    renameButton:SetHeight(25)
    renameButton:SetPoint("LEFT", duplicateButton, "RIGHT", 4, 0)
    renameButton:SetText("Rename")
    renameButton:SetScript("OnClick", function()
        local source = IF.profileUISelectedName
        if not source then return end
        local ok, result = IF:RenameProfile(source, IF.profileNameEdit:GetText())
        if not ok then IF:Print(result or "Could not rename profile.", true) else IF.profileNameEdit:SetText("") end
    end)

    local deleteButton = CreateFrame("Button", nil, workspace, "UIPanelButtonTemplate")
    deleteButton:SetWidth(72)
    deleteButton:SetHeight(25)
    deleteButton:SetPoint("TOPLEFT", workspace, "TOPLEFT", 228, -190)
    deleteButton:SetText("Delete")
    deleteButton:SetScript("OnClick", function()
        local name = IF.profileUISelectedName
        if not name then return end
        IF.pendingProfileDeleteName = name
        if StaticPopup_Show then
            StaticPopup_Show("INTERACTIONFRAME_DELETE_PROFILE")
        end
    end)
    IF.profileDeleteButton = deleteButton

    local useNameButton = CreateFrame("Button", nil, workspace, "UIPanelButtonTemplate")
    useNameButton:SetWidth(154)
    useNameButton:SetHeight(25)
    useNameButton:SetPoint("LEFT", deleteButton, "RIGHT", 4, 0)
    useNameButton:SetText("Use Selected Name")
    useNameButton:SetScript("OnClick", function()
        if IF.profileUISelectedName then
            IF.profileNameEdit:SetText(IF.profileUISelectedName)
            IF.profileNameEdit:HighlightText()
            IF.profileNameEdit:SetFocus()
        end
    end)

    page.cursorY = page.cursorY - 258

    AddSection(page, "Copy one section")
    AddText(page, "Copy only one settings area between the selected profile and the active profile. This is useful when you want the same keys, NPC Rules, Quest Rules, appearance, or automation without cloning the whole profile.", 60, "GameFontHighlightSmall")
    IF.profileCopySectionKey = IF.profileCopySectionKey or "input"
    IF.profileSectionButton = AddValueButtonRow(page, "Section to copy", IF.GetProfileSectionLabel and IF:GetProfileSectionLabel(IF.profileCopySectionKey) or "Keys & interaction", function(self)
        local options = IF.GetProfileSectionOptions and IF:GetProfileSectionOptions() or {}
        local nextIndex = 1
        for index, info in ipairs(options) do
            if info.key == IF.profileCopySectionKey then nextIndex = (index % #options) + 1 break end
        end
        local info = options[nextIndex]
        if info then IF.profileCopySectionKey = info.key; self:SetText(info.label) end
    end, "The destination section is replaced; all other sections in that profile stay untouched.")
    IF.profileCopyToActiveButton = AddButton(page, "Selected -> Active", 190, function()
        local selected = IF.profileUISelectedName
        local active = IF:GetActiveProfileName()
        local ok, err = IF:CopyProfileSection(selected, active, IF.profileCopySectionKey)
        if not ok then IF:Print(err or "Could not copy profile section.", true) end
    end)
    IF.profileCopyFromActiveButton = AddButton(page, "Active -> Selected", 190, function()
        local selected = IF.profileUISelectedName
        local active = IF:GetActiveProfileName()
        local ok, err = IF:CopyProfileSection(active, selected, IF.profileCopySectionKey)
        if not ok then IF:Print(err or "Could not copy profile section.", true) end
    end)

    AddSection(page, "Transfer")
    AddText(page, "Export creates a plain-text, data-only profile string. Import validates the format and known settings sections before storing anything. Imported text is never passed to loadstring() or executed as Lua, and imported profiles never activate automatically.", 68, "GameFontHighlightSmall")

    local transferButtons = CreateFrame("Frame", nil, page)
    transferButtons:SetWidth(472)
    transferButtons:SetHeight(30)
    transferButtons:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)

    local exportButton = CreateFrame("Button", nil, transferButtons, "UIPanelButtonTemplate")
    exportButton:SetWidth(126)
    exportButton:SetHeight(26)
    exportButton:SetPoint("TOPLEFT", transferButtons, "TOPLEFT", 0, 0)
    exportButton:SetText("Export Selected")
    exportButton:SetScript("OnClick", function()
        local name = IF.profileUISelectedName or IF:GetActiveProfileName()
        local text, err = IF:ExportProfile(name)
        if not text then
            IF:Print(err or "Could not export profile.", true)
            return
        end
        IF.profileTransferEdit:SetText(text)
        IF.profileTransferEdit:SetFocus()
        IF.profileTransferEdit:HighlightText()
        IF.profileTransferStatus:SetText("Exported '" .. tostring(name) .. "'. Press Ctrl+C to copy the highlighted text.")
    end)

    local importButton = CreateFrame("Button", nil, transferButtons, "UIPanelButtonTemplate")
    importButton:SetWidth(126)
    importButton:SetHeight(26)
    importButton:SetPoint("LEFT", exportButton, "RIGHT", 5, 0)
    importButton:SetText("Import as New")
    importButton:SetScript("OnClick", function()
        local ok, result = IF:ImportProfileText(IF.profileTransferEdit:GetText() or "")
        if not ok then
            IF.profileTransferStatus:SetText("Import failed: " .. tostring(result or "invalid profile text"))
            IF:Print("profile import failed: " .. tostring(result or "invalid profile text"), true)
            return
        end
        IF.profileTransferStatus:SetText("Imported '" .. tostring(result) .. "'. It is saved but not active; select it above and Switch when ready.")
    end)

    local clearButton = CreateFrame("Button", nil, transferButtons, "UIPanelButtonTemplate")
    clearButton:SetWidth(76)
    clearButton:SetHeight(26)
    clearButton:SetPoint("LEFT", importButton, "RIGHT", 5, 0)
    clearButton:SetText("Clear")
    clearButton:SetScript("OnClick", function()
        IF.profileTransferEdit:SetText("")
        IF.profileTransferEdit:ClearFocus()
        IF.profileTransferStatus:SetText("Transfer box cleared.")
    end)

    local formatLabel = CreateLabel(transferButtons, "Format IFPROFILE-" .. tostring(IF.GetProfileTransferFormatVersion and IF:GetProfileTransferFormatVersion() or 1), "GameFontHighlightSmall", 120, 22)
    formatLabel:SetPoint("RIGHT", transferButtons, "RIGHT", 0, 0)
    formatLabel:SetJustifyH("RIGHT")

    page.cursorY = page.cursorY - 38

    local transferFrame = CreateNPCWorkspacePanel(page, 482, 230)
    transferFrame:SetPoint("TOPLEFT", page, "TOPLEFT", 14, page.cursorY)
    IF.profileTransferFrame = transferFrame

    local textScroll = CreateFrame("ScrollFrame", "InteractionFrameProfileTransferScrollFrame", transferFrame, "UIPanelScrollFrameTemplate")
    textScroll:SetPoint("TOPLEFT", transferFrame, "TOPLEFT", 8, -8)
    textScroll:SetPoint("BOTTOMRIGHT", transferFrame, "BOTTOMRIGHT", -28, 8)
    IF.profileTransferScroll = textScroll

    local edit = CreateFrame("EditBox", nil, textScroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    edit:SetWidth(438)
    edit:SetHeight(210)
    edit:SetMaxLetters(1500000)
    edit:SetTextInsets(4, 4, 4, 4)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        local _, newlineCount = string.gsub(text, "\n", "\n")
        local desired = math.max(210, math.min(30000, ((newlineCount + 2) * 14) + 16))
        self:SetHeight(desired)
        if IF.profileTransferScroll and IF.profileTransferScroll.UpdateScrollChildRect then
            IF.profileTransferScroll:UpdateScrollChildRect()
        end
    end)
    textScroll:SetScrollChild(edit)
    IF.profileTransferEdit = edit

    page.cursorY = page.cursorY - 242
    IF.profileTransferStatus = AddText(page, "Export a selected profile or paste an InteractionFrame profile string above.", 42, "GameFontHighlightSmall")

    AddText(page, "Profile scope: settings, contextual bindings, automation, NPC rules, reward assistance, appearance, gossip enhancements, safety, and diagnostics. Temporary runtime state (automation history, current NPC, open windows, Pause Auto) is never transferred.", 64, "GameFontHighlightSmall")
    FinishPage(page)
end

function IF:RefreshProfileOptions()
    if not self.db or not self.profileWorkspace then
        return
    end
    if self.EnsureProfileStore then self:EnsureProfileStore() end

    local active = self.GetActiveProfileName and self:GetActiveProfileName() or "Default"
    local names = self.GetProfileNames and self:GetProfileNames() or { active }
    if not self.profileUISelectedName or not self:ProfileExists(self.profileUISelectedName) then
        self.profileUISelectedName = active
    end
    local selected = self.profileUISelectedName

    if self.profileActiveStatus then
        self.profileActiveStatus:SetText("Active profile: |cff55dd55" .. tostring(active) .. "|r   |cff888888(" .. tostring(#names) .. " saved)|r")
    end
    if self.profileSelectedStatus then
        local suffix = selected == active and "  |cff55dd55ACTIVE|r" or ""
        self.profileSelectedStatus:SetText(tostring(selected or "None") .. suffix)
    end

    if self.profileListRows and self.profileListScrollChild then
        while #self.profileListRows < #names do
            local index = #self.profileListRows + 1
            local row = CreateFrame("Button", nil, self.profileListScrollChild, "UIPanelButtonTemplate")
            row:SetWidth(160)
            row:SetHeight(27)
            row:SetPoint("TOPLEFT", self.profileListScrollChild, "TOPLEFT", 0, -((index - 1) * 29))
            row:SetScript("OnClick", function(self)
                IF.profileUISelectedName = self.profileName
                IF:RefreshProfileOptions()
            end)
            self.profileListRows[index] = row
        end
        self.profileListScrollChild:SetHeight(math.max(198, #names * 29))
        for index, row in ipairs(self.profileListRows) do
            local name = names[index]
            if name then
                row.profileName = name
                local prefix = name == active and "* " or ""
                row:SetText(prefix .. tostring(name))
                SetChoiceButtonState(row, name == selected, name == active and {0.45, 1.0, 0.45} or {1.0, 0.82, 0.0})
                row:Show()
            else
                row.profileName = nil
                row:Hide()
            end
        end
        if self.profileListScrollFrame and self.profileListScrollFrame.UpdateScrollChildRect then
            self.profileListScrollFrame:UpdateScrollChildRect()
        end
    end

    if self.profileSwitchButton then
        if selected and selected ~= active then self.profileSwitchButton:Enable() else self.profileSwitchButton:Disable() end
    end
    if self.profileDeleteButton then
        if selected and selected ~= active and #names > 1 then self.profileDeleteButton:Enable() else self.profileDeleteButton:Disable() end
    end
    if self.profileResetButton then
        if selected then self.profileResetButton:Enable() else self.profileResetButton:Disable() end
    end
    if self.profileSectionButton and self.GetProfileSectionLabel then
        self.profileSectionButton:SetText(self:GetProfileSectionLabel(self.profileCopySectionKey or "input"))
    end
    if self.profileCopyToActiveButton then
        if selected and selected ~= active then self.profileCopyToActiveButton:Enable() else self.profileCopyToActiveButton:Disable() end
    end
    if self.profileCopyFromActiveButton then
        if selected and selected ~= active then self.profileCopyFromActiveButton:Enable() else self.profileCopyFromActiveButton:Disable() end
    end
end

local function BuildDiagnostics(page)
    AddHeader(page, "Diagnostics & Help")
    AddSection(page, "Diagnostics")
    IF.debugCheckbox = AddCheckbox(page, "Enable debug messages", function()
        return IF.db.diagnostics.debug
    end, function(value)
        IF.db.diagnostics.debug = value
        IF:RefreshOptions()
        IF:Print("debug messages " .. (value and "enabled." or "disabled."), true)
    end, "When enabled, InteractionFrame prints detected interaction events, contextual binding changes, and action decisions.")

    IF.contextStatusText = AddText(page, "Detected context: none | Selectable entries: 0", 24, "GameFontNormal")
    IF.lastActionStatusText = AddText(page, "Last manual action: none", 34, "GameFontHighlightSmall")
    IF.lastAutomationStatusText = AddText(page, "Last automation decision: none", 48, "GameFontHighlightSmall")
    IF.lastAutomationSourceText = AddText(page, "Reason/source: none", 42, "GameFontHighlightSmall")

    AddSection(page, "Recent automation decisions")
    IF.automationHistoryLines = {}
    for index = 1, 6 do
        IF.automationHistoryLines[index] = AddText(page, tostring(index) .. ". -", 46, "GameFontHighlightSmall")
    end
    AddButton(page, "Print Why", 120, function()
        if IF.PrintAutomationWhy then IF:PrintAutomationWhy() end
    end, "Prints the last automation decision, its source, action, target, and NPC to chat.")
    AddButton(page, "Print History", 120, function()
        if IF.PrintAutomationHistory then IF:PrintAutomationHistory() end
    end, "Prints the recent automation decision history to chat.")
    AddButton(page, "Clear History", 120, function()
        if IF.ClearAutomationHistory then IF:ClearAutomationHistory() end
    end, "Clears only the temporary runtime decision history; no settings or NPC rules are changed.")

    AddSection(page, "Build information")
    AddText(page, "Addon: InteractionFrame", 20)
    AddText(page, "Version: " .. IF.version, 20)
    AddText(page, "Target client: " .. IF.clientVersion .. " (Interface 30300)", 22)
    AddText(page, "Slash commands: /if, /if status, /if perf, /if general, /if automation, /if npc, /if quests, /if safety, /if profiles, /if why, /if history, /if modifier, /if adapter add|remove|list, /if compat on|off, /if context, /if bindings, /if enable, /if disable, /if toggle, /if debug on|off, /if reset, /if help", 58)
    AddButton(page, "Print Context to Chat", 190, function()
        IF:PrintInteractionContext()
    end)
    AddButton(page, "Print Bindings to Chat", 190, function()
        IF:PrintBindings()
    end)
    AddButton(page, "Print Automation Status", 190, function()
        IF:PrintAutomationStatus()
    end)
    AddButton(page, "Print Current NPC", 190, function()
        IF:PrintCurrentNPC()
    end)
    AddButton(page, "Restore Default Settings", 190, function()
        if StaticPopup_Show then
            StaticPopup_Show("INTERACTIONFRAME_RESET_CONFIRM")
        end
    end)
    FinishPage(page)
end

function IF:UpdateOptionsLayout()
    if not self.optionsFrame or not self.optionsScrollFrame or not self.optionsPages then
        return
    end

    local scrollWidth = self.optionsScrollFrame:GetWidth() or 510
    local pageWidth = math.max(510, math.floor(scrollWidth - 4))
    for _, page in pairs(self.optionsPages) do
        page:SetWidth(pageWidth)
    end

    if self.npcRulesIntro then
        self.npcRulesIntro:SetWidth(math.max(480, pageWidth - 30))
    end

    if self.npcWorkspaceBrowser and self.npcWorkspaceEditor then
        -- Let NPC Rules benefit from a wider window, but stop once the editor has enough
        -- room. Unbounded growth made row labels hug the far left while controls shot to
        -- the far right on large windows.
        local editorWidth = math.min(600, math.max(336, pageWidth - 174))
        local workspaceWidth = 154 + 8 + editorWidth
        self.npcWorkspaceEditor:SetWidth(editorWidth)
        if self.npcEffectivePanel then self.npcEffectivePanel:SetWidth(math.max(316, editorWidth - 20)) end
        if self.npcEffectiveHeadline then self.npcEffectiveHeadline:SetWidth(math.max(250, editorWidth - 92)) end
        if self.npcEffectiveDetails then self.npcEffectiveDetails:SetWidth(math.max(292, editorWidth - 30)) end
        if self.npcEntryHelp then
            self.npcEntryHelp:SetWidth(math.max(306, editorWidth - 30))
        end
        if self.npcPriorityScrollChild then
            local childWidth = math.max(292, editorWidth - 44)
            self.npcPriorityScrollChild:SetWidth(childWidth)
            if self.npcWorkspaceEntryRows then
                for _, row in ipairs(self.npcWorkspaceEntryRows) do
                    row:SetWidth(childWidth)
                end
            end
        end
        if self.npcWorkspaceDefaults then
            self.npcWorkspaceDefaults:SetWidth(math.max(498, workspaceWidth))
        end
        if self.npcPriorityScrollFrame and self.npcPriorityScrollFrame.UpdateScrollChildRect then
            self.npcPriorityScrollFrame:UpdateScrollChildRect()
        end
    end
end

function IF:InitializeOptions()
    if self.optionsFrame then
        return
    end

    local frame = CreateFrame("Frame", "InteractionFrameOptionsFrame", UIParent)
    self.optionsFrame = frame
    -- Frames are visible by default. Hide immediately so a later construction error can
    -- never leave a half-built options window open at login.
    frame:Hide()
    local maxWidth = math.max(790, math.floor(((UIParent and UIParent.GetWidth and UIParent:GetWidth()) or 1300) - 20))
    local maxHeight = math.max(430, math.floor(((UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 920) - 20))
    local savedWidth = self.db and self.db.window and tonumber(self.db.window.width) or 790
    local savedHeight = self.db and self.db.window and tonumber(self.db.window.height) or 535
    savedWidth = math.max(790, math.min(maxWidth, savedWidth or 790))
    savedHeight = math.max(430, math.min(maxHeight, savedHeight or 535))
    frame:SetWidth(savedWidth)
    frame:SetHeight(savedHeight)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetMinResize(790, 430)
    frame:SetMaxResize(maxWidth, maxHeight)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(selfFrame)
        selfFrame:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
    end)
    frame:SetScript("OnShow", function()
        IF:UpdateOptionsLayout()
        IF:RefreshOptions()
    end)
    frame:SetScript("OnHide", function()
        IF:HidePrivateTooltip()
    end)
    SetBackdrop(frame)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -16)
    title:SetText("InteractionFrame")

    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("NPC interaction tools |cff888888v" .. self.version .. "|r")

    local close = CreateFrame("Button", "InteractionFrameOptionsCloseButton", frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    local resizeGrip = CreateFrame("Button", "InteractionFrameOptionsResizeGrip", frame)
    resizeGrip:SetWidth(20)
    resizeGrip:SetHeight(20)
    resizeGrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
    resizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeGrip:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    resizeGrip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    resizeGrip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
    end)
    self.optionsResizeGrip = resizeGrip

    local nav = CreateFrame("Frame", nil, frame)
    nav:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -66)
    nav:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 17)
    nav:SetWidth(164)
    SetBackdrop(nav, "Interface\\DialogFrame\\UI-DialogBox-Background", "Interface\\Tooltips\\UI-Tooltip-Border", 12, { left = 3, right = 3, top = 3, bottom = 3 })

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 8, 0)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 17)
    SetBackdrop(content, "Interface\\DialogFrame\\UI-DialogBox-Background", "Interface\\Tooltips\\UI-Tooltip-Border", 12, { left = 3, right = 3, top = 3, bottom = 3 })

    self.optionsContentTitle = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self.optionsContentTitle:SetPoint("TOPLEFT", content, "TOPLEFT", 14, -12)
    self.optionsContentTitle:SetText("Overview")

    self.optionsContentDescription = CreateLabel(content, "", "GameFontHighlightSmall", nil, 26)
    self.optionsContentDescription:SetPoint("TOPLEFT", self.optionsContentTitle, "BOTTOMLEFT", 0, -5)
    self.optionsContentDescription:SetPoint("RIGHT", content, "RIGHT", -14, 0)

    local scroll = CreateFrame("ScrollFrame", "InteractionFrameOptionsScrollFrame", content, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -58)
    scroll:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -28, 10)
    self.optionsScrollFrame = scroll

    self.optionsPages = {}
    self.optionsNavButtons = {}

    self.optionsPageBuilders = {
        ["Overview"] = BuildOverview,
        ["General"] = BuildGeneral,
        ["Keybindings"] = BuildKeybindings,
        ["Automation"] = BuildAutomation,
        ["NPC Rules"] = BuildNPCRules,
        ["Quest Rules"] = BuildQuestRules,
        ["Gossip Menu"] = BuildGossip,
        ["Safety"] = BuildSafety,
        ["Profiles & Transfer"] = BuildProfiles,
        ["Diagnostics & Help"] = BuildDiagnostics,
    }

    -- Build navigation first. Even if one page fails to construct, the rest of the
    -- configuration window remains usable instead of becoming an empty shell.
    for index, pageName in ipairs(PAGE_ORDER) do
        local button = CreateFrame("Button", nil, nav, "UIPanelButtonTemplate")
        button:SetWidth(150)
        button:SetHeight(29)
        button:SetPoint("TOPLEFT", nav, "TOPLEFT", 7, -8 - ((index - 1) * 32))
        button:SetText(pageName)
        button:SetScript("OnClick", function()
            IF:SelectOptionsPage(pageName)
        end)
        self.optionsNavButtons[pageName] = button
    end

    -- Pages are built on first visit. This keeps the normal /if-closed gameplay
    -- footprint small and also avoids constructing pages a user never opens.

    frame:SetScript("OnSizeChanged", function(selfFrame, width, height)
        if IF.db and IF.db.window then
            IF.db.window.width = math.floor((width or selfFrame:GetWidth()) + 0.5)
            IF.db.window.height = math.floor((height or selfFrame:GetHeight()) + 0.5)
        end
        IF:UpdateOptionsLayout()
    end)
    if self.db and self.db.window then
        self.db.window.width = math.floor(frame:GetWidth() + 0.5)
        self.db.window.height = math.floor(frame:GetHeight() + 0.5)
    end
    self:UpdateOptionsLayout()

    if not UISpecialFrames then
        UISpecialFrames = {}
    end
    local alreadyRegistered = false
    for _, specialName in ipairs(UISpecialFrames) do
        if specialName == "InteractionFrameOptionsFrame" then
            alreadyRegistered = true
            break
        end
    end
    if not alreadyRegistered then
        table.insert(UISpecialFrames, "InteractionFrameOptionsFrame")
    end

    StaticPopupDialogs["INTERACTIONFRAME_RESET_CONFIRM"] = {
        text = "Restore all InteractionFrame settings to their defaults?",
        button1 = YES,
        button2 = NO,
        OnAccept = function()
            IF:ResetSettings()
        end,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }

    StaticPopupDialogs["INTERACTIONFRAME_DELETE_NPC_RULE"] = {
        text = "Forget the saved custom behavior for this NPC? Recent-NPC history is kept.",
        button1 = YES,
        button2 = NO,
        OnAccept = function()
            if IF.pendingRuleDeleteKey then
                IF:DeleteNPCRule(IF.pendingRuleDeleteKey)
            end
            IF.pendingRuleDeleteKey = nil
        end,
        OnCancel = function()
            IF.pendingRuleDeleteKey = nil
        end,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }

    StaticPopupDialogs["INTERACTIONFRAME_DELETE_QUEST_RULE"] = {
        text = "Forget the saved custom behavior for this quest? Recent quest history and learned requirements are kept.",
        button1 = YES,
        button2 = NO,
        OnAccept = function()
            local title = IF.pendingQuestDeleteTitle
            IF.pendingQuestDeleteTitle = nil
            if title and IF.DeleteQuestRule then IF:DeleteQuestRule(title) end
        end,
        OnCancel = function() IF.pendingQuestDeleteTitle = nil end,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }

    StaticPopupDialogs["INTERACTIONFRAME_DELETE_PROFILE"] = {
        text = "Delete the selected InteractionFrame profile? This cannot be undone.",
        button1 = YES,
        button2 = NO,
        OnAccept = function()
            local name = IF.pendingProfileDeleteName
            IF.pendingProfileDeleteName = nil
            if name and IF.DeleteProfile then
                local ok, err = IF:DeleteProfile(name)
                if not ok then IF:Print(err or "Could not delete profile.", true) end
            end
        end,
        OnCancel = function() IF.pendingProfileDeleteName = nil end,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }

    StaticPopupDialogs["INTERACTIONFRAME_RESET_PROFILE"] = {
        text = "Reset the selected InteractionFrame profile to defaults? Saved NPC rules and custom bindings in that profile will be cleared.",
        button1 = YES,
        button2 = NO,
        OnAccept = function()
            local name = IF.pendingProfileResetName
            IF.pendingProfileResetName = nil
            if name and IF.ResetProfile then
                local ok, err = IF:ResetProfile(name)
                if not ok then IF:Print(err or "Could not reset profile.", true) end
            end
        end,
        OnCancel = function() IF.pendingProfileResetName = nil end,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }

    StaticPopupDialogs["INTERACTIONFRAME_RESET_SECTION"] = {
        text = "Reset this InteractionFrame settings area to defaults? Other areas and named profiles are kept.",
        button1 = YES,
        button2 = NO,
        OnAccept = function()
            local section = IF.pendingSectionReset
            IF.pendingSectionReset = nil
            if section and IF.ResetSettingsSection then
                IF:ResetSettingsSection(section)
            end
        end,
        OnCancel = function() IF.pendingSectionReset = nil end,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }

    self.currentOptionsPage = nil
    frame:Hide()
end

function IF:EnsureOptionsPage(pageName)
    if not self.optionsFrame or not self.optionsScrollFrame or not self.optionsPages then
        return nil
    end
    if self.optionsPages[pageName] then
        return self.optionsPages[pageName]
    end

    local builder = self.optionsPageBuilders and self.optionsPageBuilders[pageName] or nil
    if not builder then
        return nil
    end

    local page = CreateFrame("Frame", nil, self.optionsScrollFrame)
    local scrollWidth = self.optionsScrollFrame:GetWidth() or 510
    page:SetWidth(math.max(510, math.floor(scrollWidth - 4)))
    page:SetHeight(120)
    page.cursorY = -10
    self.optionsPages[pageName] = page

    local ok, err = pcall(builder, page)
    if not ok then
        page.cursorY = -10
        AddHeader(page, pageName .. " unavailable")
        AddText(page, "This page hit an initialization error. Other InteractionFrame pages remain available.", 48)
        AddText(page, tostring(err), 86, "GameFontHighlightSmall")
        FinishPage(page)
        IF:Print("options page '" .. pageName .. "' failed to initialize: " .. tostring(err), true)
    end
    page:Hide()
    self:UpdateOptionsLayout()
    return page
end

function IF:SelectOptionsPage(pageName)
    self:HidePrivateTooltip()
    if not self.optionsFrame or not self.optionsPages then
        return
    end

    if not PAGE_INFO[pageName] then
        pageName = "Overview"
    end
    local page = self:EnsureOptionsPage(pageName)
    if not page then
        return
    end

    for name, builtPage in pairs(self.optionsPages) do
        builtPage:Hide()
        local button = self.optionsNavButtons[name]
        if button and button:GetFontString() then
            if name == pageName then
                button:GetFontString():SetTextColor(1, 0.82, 0)
            else
                button:GetFontString():SetTextColor(1, 1, 1)
            end
        end
    end

    -- Buttons for pages not built yet still need their inactive color.
    for name, button in pairs(self.optionsNavButtons or {}) do
        if not self.optionsPages[name] and button and button:GetFontString() then
            if name == pageName then
                button:GetFontString():SetTextColor(1, 0.82, 0)
            else
                button:GetFontString():SetTextColor(1, 1, 1)
            end
        end
    end


    page:Show()
    self.optionsScrollFrame:SetScrollChild(page)
    self.optionsScrollFrame:SetVerticalScroll(0)

    local info = PAGE_INFO[pageName]
    self.optionsContentTitle:SetText(info.title)
    self.optionsContentDescription:SetText(info.description)
    self.currentOptionsPage = pageName
    self:RefreshOptions()
end

function IF:RefreshOptions()
    -- Runtime modules call RefreshOptions after many state changes. When /if is closed,
    -- none of those changes need to touch hundreds of hidden widgets. Record that a
    -- refresh is pending and let OnShow render the latest state once.
    if not self.optionsFrame or not self.optionsFrame:IsShown() then
        self.optionsRefreshPending = true
        return
    end
    self.optionsRefreshPending = nil

    if self.currentOptionsPage ~= "NPC Rules" then
        self:HidePrivateTooltip()
    end
    if self.masterCheckbox and self.db then
        self.masterCheckbox:SetChecked(self.db.enabled and true or false)
    end

    if self.currentOptionsPage == "Profiles & Transfer" and self.RefreshProfileOptions then
        self:RefreshProfileOptions()
    end

    if self.statusMessagesCheckbox and self.db then
        self.statusMessagesCheckbox:SetChecked(self.db.general.showStatusMessages and true or false)
    end

    if self.inputEnabledCheckbox and self.db then
        self.inputEnabledCheckbox:SetChecked(self.db.input.enabled and true or false)
    end

    if self.keyLabelsCheckbox and self.db then
        self.keyLabelsCheckbox:SetChecked(self.db.input.showKeyLabels and true or false)
    end

    if self.feedbackCheckbox and self.db then
        self.feedbackCheckbox:SetChecked(self.db.input.showSelectionFeedback and true or false)
    end

    if self.visualCompatibilityCheckbox and self.db then
        self.visualCompatibilityCheckbox:SetChecked(self:IsVisualCompatibilityMode())
    end
    if self.visualCompatibilityStatusText and self.db then
        if self:IsVisualCompatibilityMode() then
            self.visualCompatibilityStatusText:SetText("Visual compatibility: |cffffcc55On|r - overlays hidden; keys and automation remain active")
        else
            self.visualCompatibilityStatusText:SetText("Visual compatibility: |cff55dd55Off|r - normal InteractionFrame visuals enabled")
        end
    end

    if self.debugCheckbox and self.db then
        self.debugCheckbox:SetChecked(self.db.diagnostics.debug and true or false)
    end

    if self.overviewStatusText and self.db then
        if self.db.enabled then
            self.overviewStatusText:SetText("Addon: |cff55dd55Enabled|r")
        else
            self.overviewStatusText:SetText("Addon: |cffff5555Disabled|r (configuration remains available)")
        end
    end
    if self.overviewProfileText and self.db then
        local profile = self.GetActiveProfileName and self:GetActiveProfileName() or "Default"
        self.overviewProfileText:SetText("Profile: |cffffcc55" .. tostring(profile) .. "|r")
    end
    if self.overviewInputText and self.db then
        self.overviewInputText:SetText("Contextual keys: " .. (self.db.input.enabled and "|cff55dd55On|r" or "|cffff5555Off|r"))
    end
    if self.overviewAutomationText and self.db then
        local text = self.db.automation.enabled and "|cff55dd55On|r" or "|cffff7777Off|r"
        if self.db.automation.dryRun then text = text .. "  |cffffcc55(Dry Run)|r" end
        if self.IsInteractionAutomationPaused and self:IsInteractionAutomationPaused() then text = text .. "  |cffff9955(Paused)|r" end
        self.overviewAutomationText:SetText("Automation: " .. text)
    end
    if self.overviewModifierText and self.GetAutomationModifierStatusText then
        self.overviewModifierText:SetText("Automation gate: " .. tostring(self:GetAutomationModifierStatusText()))
    end
    if self.overviewContextText then
        local context = self.interactionContext or {}
        local count = context.targets and #context.targets or 0
        local label = self.DescribeContext and self:DescribeContext(context.kind) or tostring(context.kind or "none")
        self.overviewContextText:SetText("Interaction: " .. tostring(label) .. " | Selectable: " .. tostring(count))
    end
    if self.overviewNPCText then
        if self.currentNPC then
            self.overviewNPCText:SetText("NPC: " .. tostring(self.currentNPC.name or "NPC") .. (self.currentNPC.id and (" | ID " .. tostring(self.currentNPC.id)) or ""))
        else
            self.overviewNPCText:SetText("NPC: none")
        end
    end
    if self.overviewVisualText then
        local theme = self.GetGossipThemeLabel and self:GetGossipThemeLabel() or "Blizzard Native"
        if self:IsVisualCompatibilityMode() then
            self.overviewVisualText:SetText("Visuals: |cffffcc55Compatibility mode|r - overlays hidden")
        else
            self.overviewVisualText:SetText("Visuals: " .. tostring(theme))
        end
    end
    if self.overviewPauseButton then
        local automationOn = self.db.automation and self.db.automation.enabled
        if not automationOn then
            self.overviewPauseButton:SetText("Automation Is Off")
            self.overviewPauseButton:Disable()
        else
            self.overviewPauseButton:Enable()
            self.overviewPauseButton:SetText(self.IsInteractionAutomationPaused and self:IsInteractionAutomationPaused() and "Resume Automation" or "Pause Automation")
        end
    end
    if self.overviewDryRunButton then
        self.overviewDryRunButton:SetText("Dry Run: " .. (self.db.automation.dryRun and "On" or "Off"))
        if self.db.automation.enabled then self.overviewDryRunButton:Enable() else self.overviewDryRunButton:Disable() end
    end
    if self.overviewCurrentNPCButton then
        if self.currentNPC then self.overviewCurrentNPCButton:Enable() else self.overviewCurrentNPCButton:Disable() end
    end

    if self.bindingOptionButtons and self.db then
        for action, buttons in pairs(self.bindingOptionButtons) do
            if buttons.primary and not buttons.primary.capturing then
                buttons.primary:SetText(self:FormatKeyForDisplay(self:GetBinding(action)))
            end
            if buttons.secondary and not buttons.secondary.capturing then
                buttons.secondary:SetText(self:FormatKeyForDisplay(self.GetSecondaryBinding and self:GetSecondaryBinding(action) or ""))
            end
        end
    end
    if self.questScrollCheckbox and self.db then
        self.questScrollCheckbox:SetChecked(self.db.input.scrollQuestText and true or false)
    end
    if self.keyCooldownButton and self.GetInteractionKeyCooldownLabel then
        self.keyCooldownButton:SetText(self:GetInteractionKeyCooldownLabel())
    end
    if self.customAdapterSummary and self.GetCustomAdapters then
        local adapters = self:GetCustomAdapters()
        if #adapters == 0 then
            self.customAdapterSummary:SetText("Registered: none")
        else
            local shown = {}
            for index = 1, math.min(#adapters, 6) do table.insert(shown, tostring(adapters[index])) end
            local suffix = #adapters > 6 and ("\n...and " .. tostring(#adapters - 6) .. " more") or ""
            self.customAdapterSummary:SetText("Registered (" .. tostring(#adapters) .. "): " .. table.concat(shown, ", ") .. suffix)
        end
    end

    if self.automationEnabledCheckbox and self.db then
        self.automationEnabledCheckbox:SetChecked(self.db.automation.enabled and true or false)
    end
    if self.autoAcceptCheckbox and self.db then
        self.autoAcceptCheckbox:SetChecked(self.db.automation.acceptQuests and true or false)
    end
    if self.autoTrivialCheckbox and self.db then
        self.autoTrivialCheckbox:SetChecked(self.db.automation.acceptTrivialQuests and true or false)
    end
    if self.globalPriorityRows and self.GetGlobalPriority then
        local priority = self:GetGlobalPriority()
        for index, row in ipairs(self.globalPriorityRows) do
            local key = priority[index]
            if key then
                row.priorityKey = key
                row.rank:SetText(tostring(index))
                row.label:SetText(self:GetGlobalPriorityLabel(key))
                if index > 1 then row.upButton:Enable() else row.upButton:Disable() end
                if index < #priority then row.downButton:Enable() else row.downButton:Disable() end
                row:Show()
            else
                row.priorityKey = nil
                row:Hide()
            end
        end
    end
    if self.autoTurnInCheckbox and self.db then
        self.autoTurnInCheckbox:SetChecked(self.db.automation.turnInQuests and true or false)
    end
    if self.autoGossipCheckbox and self.db then
        self.autoGossipCheckbox:SetChecked(self.db.automation.simpleGossip and true or false)
    end
    if self.automationDryRunCheckbox and self.db then
        self.automationDryRunCheckbox:SetChecked(self.db.automation.dryRun and true or false)
    end
    if self.automationFeedbackCheckbox and self.db then
        self.automationFeedbackCheckbox:SetChecked(self.db.automation.showActionFeedback and true or false)
    end
    if self.vendorHintCheckbox and self.db then
        self.vendorHintCheckbox:SetChecked(self.db.rewards.highlightBestVendor and true or false)
    end
    if self.vendorAnimationCheckbox and self.db then
        self.vendorAnimationCheckbox:SetChecked(self.db.rewards.animateBestVendor and true or false)
    end
    if self.vendorValuesCheckbox and self.db then
        self.vendorValuesCheckbox:SetChecked(self.db.rewards.showVendorValues and true or false)
    end
    if self.rewardSpeedButton and self.GetRewardAnimationSpeedLabel then
        self.rewardSpeedButton:SetText(self:GetRewardAnimationSpeedLabel())
    end
    if self.rewardIntensityButton and self.GetRewardAnimationIntensityLabel then
        self.rewardIntensityButton:SetText(self:GetRewardAnimationIntensityLabel())
    end
    if self.automationStatusText and self.GetAutomationStatusText then
        self.automationStatusText:SetText(self:GetAutomationStatusText())
    end
    if self.automationDecisionText then
        self.automationDecisionText:SetText("Last decision: " .. tostring(self.lastAutomationDecision or "none"))
    end

    if self.gossipDockCheckbox and self.db and self.db.gossip then
        self.gossipDockCheckbox:SetChecked(self.db.gossip.utilityDock and true or false)
    end
    if self.gossipDockSideButton and self.GetGossipDockSideLabel then
        self.gossipDockSideButton:SetText(self:GetGossipDockSideLabel())
    end
    if self.gossipThemeButton and self.GetGossipThemeLabel then
        self.gossipThemeButton:SetText(self:GetGossipThemeLabel())
    end

    if self.modifierModeButton and self.GetAutomationModifierModeLabel then
        self.modifierModeButton:SetText(self:GetAutomationModifierModeLabel())
    end
    if self.modifierKeyButton and self.GetAutomationModifierKey then
        self.modifierKeyButton:SetText(self:GetAutomationModifierKey())
        if self.GetAutomationModifierMode and self:GetAutomationModifierMode() == "none" then self.modifierKeyButton:Disable() else self.modifierKeyButton:Enable() end
    end
    if self.safetyStatusText and self.GetAutomationModifierStatusText then
        self.safetyStatusText:SetText(self:GetAutomationModifierStatusText())
    end
    if self.excludeCurrentNPCButton then
        if self.currentNPC then
            self.excludeCurrentNPCButton:Enable()
            self.excludeCurrentNPCButton:SetText(self.IsNPCExcluded and self:IsNPCExcluded(self.currentNPC) and "Allow Current NPC" or "Block Current NPC")
        else
            self.excludeCurrentNPCButton:Disable()
            self.excludeCurrentNPCButton:SetText("Block Current NPC")
        end
    end
    if self.excludedNPCSummary and self.GetExcludedNPCs then
        local list = self:GetExcludedNPCs()
        local names = {}
        for _, info in pairs(list) do table.insert(names, tostring((type(info) == "table" and info.name) or "NPC")) end
        table.sort(names)
        if #names == 0 then self.excludedNPCSummary:SetText("Blocked NPCs: none")
        else
            local shown = {}
            for index = 1, math.min(#names, 6) do table.insert(shown, names[index]) end
            self.excludedNPCSummary:SetText("Blocked NPCs (" .. tostring(#names) .. "): " .. table.concat(shown, ", ") .. (#names > 6 and "\n...use the current NPC button to remove entries as you revisit them." or ""))
        end
    end

    if self.autoSaveNPCCheckbox and self.GetAutoSaveNPCs then
        self.autoSaveNPCCheckbox:SetChecked(self:GetAutoSaveNPCs())
    end
    if self.npcDefaultUnknownButtons and self.GetDefaultUnknownPolicy then
        local defaultPolicy = self:GetDefaultUnknownPolicy()
        local order = { "inherit", "manual", "ignore" }
        for index, value in ipairs(order) do
            local activeColor = value == "inherit" and {0.45, 0.85, 1.0} or (value == "manual" and {1.0, 0.82, 0.20} or {1.0, 0.45, 0.45})
            SetChoiceButtonState(self.npcDefaultUnknownButtons[index], defaultPolicy == value, activeColor)
        end
    end

    if self.currentOptionsPage == "NPC Rules" then
    -- NPC Rules master-detail workspace refresh.
    if self.npcSavedModeButton then
        SetChoiceButtonState(self.npcSavedModeButton, (self.npcBrowserMode or "saved") == "saved")
    end
    if self.npcRecentModeButton then
        SetChoiceButtonState(self.npcRecentModeButton, (self.npcBrowserMode or "saved") == "recent")
    end

    if self.npcCurrentButton then
        if self.currentNPC then
            local name = tostring(self.currentNPC.name or "NPC")
            if string.len(name) > 17 then name = string.sub(name, 1, 16) .. "..." end
            self.npcCurrentButton:SetText("Current: " .. name)
            self.npcCurrentButton:Enable()
        else
            self.npcCurrentButton:SetText("Current: none")
            self.npcCurrentButton:Disable()
        end
    end

    local selected = self.GetSelectedNPCIdentity and self:GetSelectedNPCIdentity() or nil
    if self.npcCurrentButton then
        SetChoiceButtonState(self.npcCurrentButton, selected and self.currentNPC and selected.key == self.currentNPC.key)
    end
    local selectedRule = selected and self.GetNPCRule and self:GetNPCRule(selected.key) or nil

    if self.npcBrowserRows then
        local searchText = self.npcSearchText or ""
        local source
        if (self.npcBrowserMode or "saved") == "recent" then
            source = self.GetFilteredRecentNPCs and self:GetFilteredRecentNPCs(searchText) or {}
        else
            source = self.GetSavedNPCRules and self:GetSavedNPCRules(searchText) or {}
        end
        for index, button in ipairs(self.npcBrowserRows) do
            local item = source[index]
            if item then
                button.npcKey = item.key
                local name = tostring(item.name or "NPC")
                if string.len(name) > 18 then name = string.sub(name, 1, 17) .. "..." end
                local prefix = selected and selected.key == item.key and "> " or ""
                local suffix = ""
                if (self.npcBrowserMode or "saved") == "saved" and self.GetNPCRuleNewEntryCount then
                    local newCount = self:GetNPCRuleNewEntryCount(item.key)
                    if newCount > 0 then suffix = "  NEW" end
                end
                button:SetText(prefix .. name .. suffix)
                SetChoiceButtonState(button, selected and selected.key == item.key)
                button:Show()
            else
                button.npcKey = nil
                SetChoiceButtonState(button, false)
                button:Hide()
            end
        end
    end

    if self.npcEditorName then
        if selected then
            self.npcEditorName:SetText(tostring(selected.name or "NPC"))
            local status
            if selectedRule then
                status = selectedRule.enabled == false and "Saved rule - paused" or "Saved rule - active"
            else
                status = "Recent NPC - not saved"
            end
            if selected.id then status = status .. "   |cff777777ID " .. tostring(selected.id) .. "|r" end
            self.npcEditorStatus:SetText(status)
        else
            self.npcEditorName:SetText("No NPC selected")
            self.npcEditorStatus:SetText("Choose Current, Saved, or Recent on the left.")
        end
    end

    if self.npcSaveButton then
        if selected then
            self.npcSaveButton:SetText(selectedRule and "Refresh choices" or "Save NPC")
            self.npcSaveButton:Enable()
        else
            self.npcSaveButton:SetText("Save NPC")
            self.npcSaveButton:Disable()
        end
    end
    if self.npcDeleteButton then
        if selectedRule then self.npcDeleteButton:Enable() else self.npcDeleteButton:Disable() end
    end
    if self.npcAlternatingRowsCheckbox and self.db and self.db.npcRules then
        self.npcAlternatingRowsCheckbox:SetChecked(self.db.npcRules.alternatingRows ~= false)
    end
    if self.npcMoveFlashCheckbox and self.db and self.db.npcRules then
        self.npcMoveFlashCheckbox:SetChecked(self.db.npcRules.moveFlash ~= false)
    end

    if self.npcRuleActiveCheckbox then
        self.npcRuleActiveCheckbox:SetChecked(selectedRule and selectedRule.enabled ~= false or false)
        if selectedRule then self.npcRuleActiveCheckbox:Enable() else self.npcRuleActiveCheckbox:Disable() end
    end

    if self.npcWorkspaceActionRows then
        for action, row in pairs(self.npcWorkspaceActionRows) do
            local state = selectedRule and self:GetNPCRuleActionState(selected.key, action) or "inherit"
            local order = { "inherit", "on", "off" }
            for index, value in ipairs(order) do
                local button = row.buttons[index]
                SetChoiceButtonState(button, selectedRule and state == value, value == "on" and {0.45, 1.0, 0.45} or (value == "off" and {1.0, 0.45, 0.45} or {1.0, 0.82, 0.0}))
                if selectedRule then button:Enable() else button:Disable() end
            end
        end
    end

    if self.npcUnknownPolicyRow then
        local currentPolicy = selectedRule and (selectedRule.unknownPolicy or self:GetDefaultUnknownPolicy()) or self:GetDefaultUnknownPolicy()
        local order = { "inherit", "manual", "ignore" }
        for index, value in ipairs(order) do
            local button = self.npcUnknownPolicyRow.buttons[index]
            local activeColor = value == "inherit" and {0.45, 0.85, 1.0} or (value == "manual" and {1.0, 0.82, 0.20} or {1.0, 0.45, 0.45})
            SetChoiceButtonState(button, selectedRule and currentPolicy == value, activeColor)
            if selectedRule then button:Enable() else button:Disable() end
        end
    end

    if self.npcWhyButton then
        if selectedRule then self.npcWhyButton:Enable() else self.npcWhyButton:Disable() end
    end

    if self.npcEffectiveHeadline and self.npcEffectiveDetails then
        local summary = self.GetNPCRuleBehaviorSummary and self:GetNPCRuleBehaviorSummary(selected, selectedRule) or nil
        local tone = summary and summary.tone or "manual"
        local color = tone == "auto" and "|cff55dd77" or (tone == "skip" and "|cffff6666" or (tone == "blocked" and "|cffff6666" or "|cffffcc55"))
        self.npcEffectiveHeadline:SetText(color .. tostring(summary and summary.headline or "No NPC selected") .. "|r")
        local function actionText(action)
            if not selectedRule or not self.GetNPCRuleConfiguredActionResult then return "-" end
            local _, label = self:GetNPCRuleConfiguredActionResult(selectedRule, action)
            if string.find(label, "Auto", 1, true) then return "|cff55dd77" .. label .. "|r" end
            return "|cffffcc55" .. label .. "|r"
        end
        local newPolicy = selectedRule and (selectedRule.unknownPolicy or self:GetDefaultUnknownPolicy()) or self:GetDefaultUnknownPolicy()
        local newLabel = self.GetUnknownPolicyLabel and self:GetUnknownPolicyLabel(newPolicy) or tostring(newPolicy)
        local newColor = newPolicy == "inherit" and "|cff66ccee" or (newPolicy == "manual" and "|cffffcc55" or "|cffff7777")
        self.npcEffectiveDetails:SetText("Accept: " .. actionText("acceptQuests") .. "   Turn in: " .. actionText("turnInQuests") .. "\nGossip/services: " .. actionText("simpleGossip") .. "   NEW: " .. newColor .. newLabel .. "|r")
    end

    local orderedEntries = {}
    if selectedRule and self.GetOrderedNPCRuleEntries then
        orderedEntries = self:GetOrderedNPCRuleEntries(selected.key)
    end
    local totalEntries = #orderedEntries
    local newCount = selectedRule and self.GetNPCRuleNewEntryCount and self:GetNPCRuleNewEntryCount(selected.key) or 0

    if self.npcEntrySummary then
        if selectedRule then
            self.npcEntrySummary:SetText(tostring(totalEntries) .. " choices" .. (newCount > 0 and ("  |cffffcc00" .. tostring(newCount) .. " NEW|r") or ""))
        else
            self.npcEntrySummary:SetText("Not saved")
        end
    end

    if self.npcPriorityScrollFrame then
        local selectedKey = selected and selected.key or nil
        if self.npcEntryScrollKey ~= selectedKey then
            self:HidePrivateTooltip()
            self.npcPriorityScrollFrame:SetVerticalScroll(0)
            self.npcEntryScrollKey = selectedKey
        end
    end

    if self.npcWorkspaceEntryRows and self.npcPriorityScrollChild then
        while #self.npcWorkspaceEntryRows < totalEntries do
            local index = #self.npcWorkspaceEntryRows + 1
            self.npcWorkspaceEntryRows[index] = CreateNPCPriorityRow(self.npcPriorityScrollChild, index)
        end

        self.npcPriorityScrollChild:SetHeight(math.max(214, totalEntries * 44))

        for rowIndex, row in ipairs(self.npcWorkspaceEntryRows) do
            local entry = orderedEntries[rowIndex]
            if entry then
                row.entryKey = entry.key
                row.rank:SetText(tostring(rowIndex))
                row.icon:SetTexture(self.GetEntryIcon and self:GetEntryIcon(entry) or "Interface\\GossipFrame\\GossipGossipIcon")
                local kindLabel = self.GetEntryKindLabel and self:GetEntryKindLabel(entry) or "Interaction"
                local displayName = tostring(entry.name or "(unnamed)")
                row.fullEntryName = displayName
                row.entryKindLabel = tostring(kindLabel)
                row.entryState = entry.state or "inherit"
                row.entryRank = rowIndex
                row.entryIsNew = entry.new and true or false
                local resolved, resolvedLabel, resolvedSource = "manual", GetNPCEntryStateLabel(row.entryState), "stored choice"
                if self.GetNPCEntryConfiguredResult then
                    resolved, resolvedLabel, resolvedSource = self:GetNPCEntryConfiguredResult(selected, selectedRule, entry)
                end
                local displayResolved = tostring(resolvedLabel)
                if row.entryState == "inherit" then
                    if displayResolved == "Auto" or displayResolved == "Global -> Auto" then displayResolved = "Follow -> Auto"
                    elseif displayResolved == "Manual" or displayResolved == "Global -> Manual" then displayResolved = "Follow -> Manual" end
                end
                row.entryResolved = resolved
                row.entryResolvedLabel = displayResolved
                row.entryResolvedSource = resolvedSource
                local newTag = entry.new and "|cff66ccffNEW|r " or ""
                local resultColor = resolved == "auto" and "|cff55dd77" or (resolved == "skip" and "|cffff6666" or (resolved == "blocked" and "|cffff6666" or "|cffffcc55"))
                row.label:SetText(newTag .. displayName .. "\n|cff777777" .. tostring(kindLabel) .. "|r  " .. resultColor .. displayResolved .. "|r")
                local buttonLabel = row.entryState == "inherit" and displayResolved or GetNPCEntryStateLabel(row.entryState)
                if string.len(buttonLabel) > 15 then buttonLabel = string.sub(buttonLabel, 1, 12) .. "..." end
                row.stateButton:SetText(buttonLabel)
                local fs = row.stateButton:GetFontString()
                if fs then
                    if resolved == "auto" then fs:SetTextColor(0.45, 1.0, 0.55)
                    elseif resolved == "skip" or resolved == "blocked" then fs:SetTextColor(1.0, 0.40, 0.40)
                    elseif resolved == "manual" then fs:SetTextColor(1.0, 0.82, 0.20)
                    else fs:SetTextColor(0.72, 0.82, 1.0) end
                end
                if rowIndex > 1 then row.upButton:Enable() else row.upButton:Disable() end
                if rowIndex < totalEntries then row.downButton:Enable() else row.downButton:Disable() end

                if row.stripe then
                    if self.db and self.db.npcRules and self.db.npcRules.alternatingRows ~= false then
                        if (rowIndex % 2) == 1 then
                            row.stripe:SetTexture(0.13, 0.095, 0.045, 0.52)
                        else
                            row.stripe:SetTexture(0.055, 0.065, 0.085, 0.58)
                        end
                        row.stripe:Show()
                    else
                        row.stripe:Hide()
                    end
                end

                if self.pendingNPCMoveFlashKey == entry.key and self.db and self.db.npcRules and self.db.npcRules.moveFlash ~= false then
                    self:StartNPCMoveFlash(row)
                end

                row:Show()
                if self.privateTooltip and self.privateTooltip:IsShown() and self.privateTooltip.owner == row then
                    self:ShowNPCEntryTooltip(row)
                end
            else
                if self.privateTooltip and self.privateTooltip.owner == row then
                    self:HidePrivateTooltip()
                end
                row.entryKey = nil
                row.fullEntryName = nil
                row.entryKindLabel = nil
                row.entryState = nil
                row.entryRank = nil
                row.entryIsNew = nil
                row:Hide()
            end
        end

        self.pendingNPCMoveFlashKey = nil

        if self.npcPriorityScrollFrame.UpdateScrollChildRect then
            self.npcPriorityScrollFrame:UpdateScrollChildRect()
        end
    end

    if self.npcReviewButton then
        if selectedRule and newCount > 0 then self.npcReviewButton:Enable() else self.npcReviewButton:Disable() end
    end
    if self.npcAcceptNewButton then
        if selectedRule and newCount > 0 then self.npcAcceptNewButton:Enable() else self.npcAcceptNewButton:Disable() end
    end
    if self.npcResetEntriesButton then
        if selectedRule and totalEntries > 0 then self.npcResetEntriesButton:Enable() else self.npcResetEntriesButton:Disable() end
    end

    end

    if self.currentOptionsPage == "Quest Rules" then
    -- Quest Rules master-detail workspace refresh.
    if self.questSavedModeButton then SetChoiceButtonState(self.questSavedModeButton, (self.questBrowserMode or "saved") == "saved") end
    if self.questRecentModeButton then SetChoiceButtonState(self.questRecentModeButton, (self.questBrowserMode or "saved") == "recent") end

    if self.questCurrentButton then
        local title = self.currentQuestTitle
        if title and title ~= "" then
            local display = tostring(title)
            if string.len(display) > 20 then display = string.sub(display, 1, 19) .. "..." end
            self.questCurrentButton:SetText("Current: " .. display)
            self.questCurrentButton:Enable()
        else
            self.questCurrentButton:SetText("Current: none")
            self.questCurrentButton:Disable()
        end
    end

    local selectedQuest = self.GetSelectedQuestIdentity and self:GetSelectedQuestIdentity() or nil
    local selectedQuestRule = selectedQuest and self.GetQuestRule and self:GetQuestRule(selectedQuest.title) or nil
    if self.questCurrentButton then
        SetChoiceButtonState(self.questCurrentButton, selectedQuest and self.currentQuestTitle and selectedQuest.key == string.lower(string.gsub(tostring(self.currentQuestTitle), "^%s*(.-)%s*$", "%1")))
    end

    if self.questBrowserRows and self.questListScrollChild then
        local source
        if (self.questBrowserMode or "saved") == "recent" then
            source = self.GetRecentQuestRules and self:GetRecentQuestRules(self.questSearchText or "") or {}
        else
            source = self.GetSavedQuestRules and self:GetSavedQuestRules(self.questSearchText or "") or {}
        end
        while #self.questBrowserRows < #source do
            local index = #self.questBrowserRows + 1
            self.questBrowserRows[index] = CreateQuestBrowserRow(self.questListScrollChild, index)
        end
        self.questListScrollChild:SetHeight(math.max(492, #source * 30))
        for index, row in ipairs(self.questBrowserRows) do
            local item = source[index]
            if item then
                row.questKey = item.key
                local title = tostring(item.title or "Quest")
                if string.len(title) > 19 then title = string.sub(title, 1, 18) .. "..." end
                local prefix = selectedQuest and selectedQuest.key == item.key and "> " or ""
                local rule = self.GetQuestRule and self:GetQuestRule(item.title) or nil
                local suffix = rule and rule.excluded and "  NEVER" or ""
                row:SetText(prefix .. title .. suffix)
                SetChoiceButtonState(row, selectedQuest and selectedQuest.key == item.key, rule and rule.excluded and {1.0, 0.45, 0.45} or {1.0, 0.82, 0.0})
                row:Show()
            else
                row.questKey = nil
                row:Hide()
            end
        end
        if self.questListScrollFrame and self.questListScrollFrame.UpdateScrollChildRect then self.questListScrollFrame:UpdateScrollChildRect() end
    end

    if self.questEditorName then
        if selectedQuest then
            self.questEditorName:SetText(tostring(selectedQuest.title or "Quest"))
            local meta = self.GetQuestMetadata and self:GetQuestMetadata(selectedQuest.title) or nil
            local parts = { selectedQuestRule and "Saved rule" or "Recent quest" }
            if meta and meta.isTrivial then table.insert(parts, "trivial") end
            if meta and meta.isDaily then table.insert(parts, "daily") end
            if meta and meta.isRepeatable then table.insert(parts, "repeatable") end
            self.questEditorStatus:SetText(table.concat(parts, " | "))
        else
            self.questEditorName:SetText("No quest selected")
            self.questEditorStatus:SetText("Choose Saved or Recent on the left.")
        end
    end
    if self.questSaveButton then
        if selectedQuest then self.questSaveButton:Enable(); self.questSaveButton:SetText(selectedQuestRule and "Rule Saved" or "Save Quest Rule")
        else self.questSaveButton:Disable(); self.questSaveButton:SetText("Save Quest Rule") end
    end
    if self.questForgetButton then if selectedQuestRule then self.questForgetButton:Enable() else self.questForgetButton:Disable() end end
    if self.questExcludedCheckbox then
        self.questExcludedCheckbox:SetChecked(selectedQuestRule and selectedQuestRule.excluded or false)
        if selectedQuest then self.questExcludedCheckbox:Enable() else self.questExcludedCheckbox:Disable() end
    end
    if self.questBehaviorRows then
        local order = { "inherit", "on", "off" }
        for action, row in pairs(self.questBehaviorRows) do
            local state = selectedQuest and self.GetQuestRuleState and self:GetQuestRuleState(selectedQuest.title, action) or "inherit"
            for index, value in ipairs(order) do
                local button = row.buttons[index]
                SetChoiceButtonState(button, selectedQuestRule and state == value, value == "on" and {0.45, 1.0, 0.45} or (value == "off" and {1.0, 0.45, 0.45} or {1.0, 0.82, 0.0}))
                if selectedQuest then button:Enable() else button:Disable() end
            end
        end
    end
    if self.questRequirementText then
        if not selectedQuest then
            self.questRequirementText:SetText("No quest selected.")
        else
            local root = self.db.questRules or {}
            local req = root.requirements and root.requirements[selectedQuest.key] or nil
            if not req then
                self.questRequirementText:SetText("No learned requirements yet. InteractionFrame learns item/money requirements when this quest reaches its progress screen.")
            else
                local parts = {}
                for _, item in ipairs(req.items or {}) do table.insert(parts, tostring(item.count or 1) .. "x item " .. tostring(item.id or "?")) end
                if tonumber(req.money or 0) and tonumber(req.money or 0) > 0 then table.insert(parts, self.FormatCopper and self:FormatCopper(req.money) or tostring(req.money) .. " copper") end
                if #parts == 0 then table.insert(parts, "No item/money requirement") end
                local ok, reason = true, "no learned requirements"
                if self.HasKnownQuestRequirements then
                    ok, reason = self:HasKnownQuestRequirements(selectedQuest.title)
                end
                self.questRequirementText:SetText(table.concat(parts, "\n") .. "\nCurrent check: " .. (ok and "|cff55dd55Ready|r" or "|cffff5555Not ready|r") .. " - " .. tostring(reason))
            end
        end
    end

    end

    if self.contextStatusText then
        local context = self.interactionContext or { kind = "none", targets = {} }
        self.contextStatusText:SetText("Detected context: " .. self:DescribeContext(context.kind) .. " | Selectable entries: " .. tostring(#(context.targets or {})))
    end

    if self.lastActionStatusText then
        self.lastActionStatusText:SetText("Last manual action: " .. tostring(self.lastInteractionAction or "none"))
    end
    if self.lastAutomationStatusText then
        self.lastAutomationStatusText:SetText("Last automation decision: " .. tostring(self.lastAutomationDecision or "none"))
    end
    if self.lastAutomationSourceText then
        local record = self.lastAutomationRecord
        local source = record and record.source or "none"
        local outcome = record and string.upper(tostring(record.outcome or "info")) or "NONE"
        self.lastAutomationSourceText:SetText("Reason/source: " .. tostring(source) .. " | " .. tostring(outcome))
    end
    if self.automationHistoryLines and self.GetAutomationHistory then
        local history = self:GetAutomationHistory()
        for index, line in ipairs(self.automationHistoryLines) do
            local record = history[index]
            if record and self.FormatAutomationHistoryRecord then
                line:SetText(tostring(index) .. ". " .. self:FormatAutomationHistoryRecord(record))
            else
                line:SetText(tostring(index) .. ". -")
            end
        end
    end

    if self.colorSwatches and self.db then
        RefreshColorSwatch("labelColor")
        RefreshColorSwatch("highlightColor")
        RefreshColorSwatch("themeAccentColor")
    end

    if self.appearancePreview and self.db then
        local lr, lg, lb = self:GetAppearanceColor("labelColor")
        self.appearancePreview.label:SetTextColor(lr, lg, lb)
        local hr, hg, hb, ha = self:GetAppearanceColor("highlightColor")
        self.appearancePreview.highlight:SetVertexColor(hr, hg, hb, ha or 0.30)
        local ar, ag, ab = self:GetAppearanceColor("themeAccentColor")
        local theme = self.GetGossipTheme and self:GetGossipTheme() or "native"
        if theme == "native" then
            self.appearancePreview:SetBackdropBorderColor(1, 1, 1, 1)
        else
            self.appearancePreview:SetBackdropBorderColor(ar, ag, ab, 0.95)
        end
        if theme == "dark" then
            self.appearancePreview:SetBackdropColor(0.01, 0.01, 0.01, 0.94)
        elseif theme == "contrast" then
            self.appearancePreview:SetBackdropColor(0.00, 0.00, 0.00, 1.00)
        else
            self.appearancePreview:SetBackdropColor(0.08, 0.08, 0.08, 0.95)
        end
    end

    if self.RefreshGossipEnhancements then
        self:RefreshGossipEnhancements(false)
    end

    if self.optionsPages and self.db then
        if self.optionsScrollFrame and self.currentOptionsPage then
            self.optionsScrollFrame:SetVerticalScroll(self.optionsScrollFrame:GetVerticalScroll() or 0)
        end
    end
end
