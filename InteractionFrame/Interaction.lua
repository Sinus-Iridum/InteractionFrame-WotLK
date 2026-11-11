-- InteractionFrame - contextual keyboard interaction engine
-- WoW 3.3.5a-safe implementation. No quest database and no automatic quest decisions in this milestone.

local IF = _G.InteractionFrame
if not IF then
    return
end

local MAX_INTERACTION_SLOTS = 20

local ACTION_ORDER = {}
local ACTION_LABELS = {}
local DEFAULT_BINDINGS = {}

for index = 1, MAX_INTERACTION_SLOTS do
    local action = "option" .. tostring(index)
    table.insert(ACTION_ORDER, action)
    ACTION_LABELS[action] = "Select interaction option " .. tostring(index)
    if index <= 9 then
        DEFAULT_BINDINGS[action] = tostring(index)
    else
        DEFAULT_BINDINGS[action] = ""
    end
end

table.insert(ACTION_ORDER, "advance")
ACTION_LABELS.advance = "Advance / confirm quest step"
DEFAULT_BINDINGS.advance = "SPACE"

local MODIFIER_ONLY = {
    LSHIFT = true, RSHIFT = true,
    LCTRL = true, RCTRL = true,
    LALT = true, RALT = true,
    UNKNOWN = true,
}

local function IsShown(frame)
    return frame and frame.IsShown and frame:IsShown()
end

local function IsVisible(frame)
    return frame and frame.IsVisible and frame:IsVisible()
end

local function FrameIsEnabled(frame)
    if not frame then
        return false
    end
    if frame.IsEnabled then
        local enabled = frame:IsEnabled()
        return enabled == true or enabled == 1
    end
    return true
end

local function Trim(text)
    text = tostring(text or "")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    return text
end

function IF:GetAppearanceColor(key)
    local appearance = self.db and self.db.appearance or nil
    local color = appearance and appearance[key] or nil
    if type(color) ~= "table" then
        color = self.defaults and self.defaults.appearance and self.defaults.appearance[key] or nil
    end
    if type(color) ~= "table" then
        return 1, 1, 1, 1
    end

    local r = tonumber(color.r or color[1] or 1) or 1
    local g = tonumber(color.g or color[2] or 1) or 1
    local b = tonumber(color.b or color[3] or 1) or 1
    local a = tonumber(color.a or color[4] or 1) or 1
    return r, g, b, a
end

function IF:SetAppearanceColor(key, r, g, b)
    if not self.db or not self.db.appearance then
        return
    end

    local color = self.db.appearance[key]
    if type(color) ~= "table" then
        color = {}
        self.db.appearance[key] = color
    end

    color.r = math.max(0, math.min(1, tonumber(r) or 1))
    color.g = math.max(0, math.min(1, tonumber(g) or 1))
    color.b = math.max(0, math.min(1, tonumber(b) or 1))

    self:RefreshVisualStyle()
    if self.RefreshGossipEnhancements then
        self:RefreshGossipEnhancements(true)
    end
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:ResetAppearanceColor(key)
    local default = self.defaults and self.defaults.appearance and self.defaults.appearance[key] or nil
    if type(default) ~= "table" or not self.db or not self.db.appearance then
        return
    end

    self.db.appearance[key] = self:CopyTable(default)
    self:RefreshVisualStyle()
    if self.RefreshGossipEnhancements then
        self:RefreshGossipEnhancements(true)
    end
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:GetActionOrder()
    return ACTION_ORDER
end

function IF:GetActionLabel(action)
    return ACTION_LABELS[action] or tostring(action)
end

function IF:GetBinding(action)
    if not self.db or not self.db.input or not self.db.input.bindings then
        return nil
    end
    return self.db.input.bindings[action]
end

function IF:GetSecondaryBinding(action)
    if not self.db or not self.db.input or type(self.db.input.secondaryBindings) ~= "table" then
        return nil
    end
    return self.db.input.secondaryBindings[action]
end

function IF:GetActionBindings(action)
    local result = {}
    local primary = self:GetBinding(action)
    local secondary = self:GetSecondaryBinding(action)
    if primary and primary ~= "" then table.insert(result, primary) end
    if secondary and secondary ~= "" and secondary ~= primary then table.insert(result, secondary) end
    return result
end

function IF:FormatKeyForDisplay(key)
    key = tostring(key or "")
    if key == "" then
        return "Unbound"
    end

    local display = key
    display = string.gsub(display, "CTRL%-", "Ctrl+")
    display = string.gsub(display, "SHIFT%-", "Shift+")
    display = string.gsub(display, "ALT%-", "Alt+")
    if display == "SPACE" then
        display = "Space"
    elseif display == "BACKSPACE" then
        display = "Backspace"
    elseif display == "DELETE" then
        display = "Delete"
    elseif display == "ENTER" then
        display = "Enter"
    end
    return display
end

function IF:AbbreviateKeyForLabel(key)
    key = tostring(key or "")
    if key == "" then
        return ""
    end
    key = string.gsub(key, "CTRL%-", "C+")
    key = string.gsub(key, "SHIFT%-", "S+")
    key = string.gsub(key, "ALT%-", "A+")
    key = string.gsub(key, "SPACE", "Spc")
    if string.len(key) > 11 then
        key = string.sub(key, 1, 10) .. "…"
    end
    return key
end

function IF:BuildKeyString(rawKey)
    local key = string.upper(tostring(rawKey or ""))
    if key == "" or MODIFIER_ONLY[key] then
        return nil
    end

    local parts = {}
    if IsControlKeyDown and IsControlKeyDown() then
        table.insert(parts, "CTRL")
    end
    if IsShiftKeyDown and IsShiftKeyDown() then
        table.insert(parts, "SHIFT")
    end
    if IsAltKeyDown and IsAltKeyDown() then
        table.insert(parts, "ALT")
    end
    table.insert(parts, key)
    return table.concat(parts, "-")
end

function IF:FindBindingConflict(action, key, slot)
    if not self.db or not self.db.input or not key or key == "" then
        return nil
    end
    local primary = self.db.input.bindings or {}
    local secondary = self.db.input.secondaryBindings or {}
    for _, otherAction in ipairs(ACTION_ORDER) do
        local p = primary[otherAction]
        local q = secondary[otherAction]
        if not (otherAction == action and slot == "primary") and p == key then
            return otherAction, "primary"
        end
        if not (otherAction == action and slot == "secondary") and q == key then
            return otherAction, "secondary"
        end
    end
    return nil
end

local function SetBindingSlot(self, action, key, slot)
    if not ACTION_LABELS[action] or not self.db or not self.db.input then
        return false, "Unknown InteractionFrame action."
    end
    self.db.input.bindings = self.db.input.bindings or {}
    self.db.input.secondaryBindings = self.db.input.secondaryBindings or {}
    slot = slot == "secondary" and "secondary" or "primary"

    key = string.upper(Trim(key))
    if key == "" then
        if slot == "secondary" then
            self.db.input.secondaryBindings[action] = ""
        else
            self.db.input.bindings[action] = ""
        end
        self:MarkBindingsDirty()
        return true
    end

    local conflict = self:FindBindingConflict(action, key, slot)
    if conflict then
        return false, "Already used by " .. self:GetActionLabel(conflict) .. "."
    end

    if slot == "secondary" then
        self.db.input.secondaryBindings[action] = key
    else
        self.db.input.bindings[action] = key
    end
    self:MarkBindingsDirty()
    return true
end

function IF:SetBinding(action, key)
    return SetBindingSlot(self, action, key, "primary")
end

function IF:SetSecondaryBinding(action, key)
    return SetBindingSlot(self, action, key, "secondary")
end

function IF:ClearBinding(action)
    return self:SetBinding(action, "")
end

function IF:ClearSecondaryBinding(action)
    return self:SetSecondaryBinding(action, "")
end

function IF:ClearAllBindingsForAction(action)
    local ok = self:SetBinding(action, "")
    self:SetSecondaryBinding(action, "")
    return ok
end

function IF:ResetBindings()
    if not self.db or not self.db.input then
        return
    end
    self.db.input.bindings = {}
    self.db.input.secondaryBindings = {}
    for action, key in pairs(DEFAULT_BINDINGS) do
        self.db.input.bindings[action] = key
    end
    self:MarkBindingsDirty()
    if self.RefreshOptions then
        self:RefreshOptions()
    end
    self:Print("interaction keybindings restored to defaults.", true)
end

function IF:PrintBindings()
    if not self.db or not self.db.input then
        return
    end
    self:Print("contextual keybindings:", true)
    for _, action in ipairs(ACTION_ORDER) do
        local primary = self:FormatKeyForDisplay(self:GetBinding(action))
        local secondary = self:FormatKeyForDisplay(self:GetSecondaryBinding(action))
        self:Print("  " .. self:GetActionLabel(action) .. " = " .. primary .. " | secondary: " .. secondary, true)
    end
end

function IF:GetInteractionKeyCooldown()
    if not self.db or not self.db.input then return 0.20 end
    local value = tonumber(self.db.input.keyCooldown)
    if not value then value = 0.20 end
    return math.max(0, math.min(1, value))
end

function IF:SetInteractionKeyCooldown(value)
    if not self.db or not self.db.input then return end
    self.db.input.keyCooldown = math.max(0, math.min(1, tonumber(value) or 0))
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
end

function IF:CycleInteractionKeyCooldown()
    local values = { 0, 0.10, 0.20, 0.35, 0.50 }
    local current = self:GetInteractionKeyCooldown()
    local nextValue = values[1]
    for index, value in ipairs(values) do
        if math.abs(current - value) < 0.001 then
            nextValue = values[(index % #values) + 1]
            break
        end
    end
    self:SetInteractionKeyCooldown(nextValue)
    return nextValue
end

function IF:GetInteractionKeyCooldownLabel()
    local value = self:GetInteractionKeyCooldown()
    if value <= 0 then return "Off" end
    return string.format("%.2fs", value)
end

local function ValidAdapterName(name)
    name = Trim(name)
    if name == "" or string.len(name) > 120 then return nil end
    if not string.match(name, "^[%a_][%w_]*$") then return nil end
    return name
end

function IF:GetCustomAdapters()
    if not self.db or not self.db.input then return {} end
    if type(self.db.input.customAdapters) ~= "table" then self.db.input.customAdapters = {} end
    return self.db.input.customAdapters
end

function IF:AddCustomAdapter(frameName)
    local name = ValidAdapterName(frameName)
    if not name then return false, "Enter a valid named UI button frame." end
    local adapters = self:GetCustomAdapters()
    for _, existing in ipairs(adapters) do
        if existing == name then return false, "That button is already registered." end
    end
    table.insert(adapters, name)
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    self:MarkBindingsDirty()
    self:Print("registered custom interaction button '" .. name .. "'. Manual contextual keys only; automation will never click it.", true)
    return true, name
end

function IF:RemoveCustomAdapter(frameName)
    local name = ValidAdapterName(frameName)
    if not name then return false, "No valid named button was provided." end
    local adapters = self:GetCustomAdapters()
    for index, existing in ipairs(adapters) do
        if existing == name then
            table.remove(adapters, index)
            if self.SaveActiveProfile then self:SaveActiveProfile() end
            self:MarkBindingsDirty()
            self:Print("removed custom interaction button '" .. name .. "'.", true)
            return true
        end
    end
    return false, "That button is not registered."
end

function IF:AddHoveredAdapter()
    local frame = GetMouseFocus and GetMouseFocus() or nil
    local name = frame and frame.GetName and frame:GetName() or nil
    if not frame or not name or type(frame.Click) ~= "function" then
        self:Print("hover a named clickable button, then use /if adapter add.", true)
        return false
    end
    local ok, result = self:AddCustomAdapter(name)
    if not ok then self:Print(result, true) end
    return ok
end

function IF:RemoveHoveredAdapter()
    local frame = GetMouseFocus and GetMouseFocus() or nil
    local name = frame and frame.GetName and frame:GetName() or nil
    if not name then
        self:Print("hover a registered named button, then use /if adapter remove.", true)
        return false
    end
    local ok, result = self:RemoveCustomAdapter(name)
    if not ok then self:Print(result, true) end
    return ok
end

function IF:PrintCustomAdapters()
    local adapters = self:GetCustomAdapters()
    if #adapters == 0 then
        self:Print("no custom interaction buttons are registered.", true)
        return
    end
    self:Print("custom manual interaction buttons:", true)
    for index, name in ipairs(adapters) do
        self:Print("  " .. tostring(index) .. ". " .. tostring(name), true)
    end
end

function IF:GetVisibleCustomAdapterFrames(result)
    result = result or {}
    for _, name in ipairs(self:GetCustomAdapters()) do
        local frame = _G[name]
        if frame and type(frame.Click) == "function" and IsVisible(frame) and FrameIsEnabled(frame) then
            result[#result + 1] = frame
        end
    end
    return result
end

function IF:SetQuestTextScrolling(enabled)
    if not self.db or not self.db.input then return end
    self.db.input.scrollQuestText = enabled and true or false
    self:RefreshQuestScrolling()
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
end

function IF:RefreshQuestScrolling()
    if QuestFrame and QuestFrame.EnableMouseWheel then
        local enabled = self.IsEnabled and self:IsEnabled()
            and self.db and self.db.input and self.db.input.scrollQuestText and true or false
        QuestFrame:EnableMouseWheel(enabled)
    end
end

function IF:ScrollVisibleQuestText(delta)
    if not self.db or not self.db.input or not self.db.input.scrollQuestText then return false end
    local frames = { _G.QuestDetailScrollFrame, _G.QuestProgressScrollFrame, _G.QuestRewardScrollFrame }
    for _, frame in ipairs(frames) do
        if frame and IsVisible(frame) and frame.GetVerticalScrollRange and frame:GetVerticalScrollRange() > 0 then
            local current = frame:GetVerticalScroll() or 0
            local maximum = frame:GetVerticalScrollRange() or 0
            local target = current - ((tonumber(delta) or 0) * 110)
            target = math.max(0, math.min(maximum, target))
            frame:SetVerticalScroll(target)
            return true
        end
    end
    return false
end

function IF:GetCurrentKeyboardFocus()
    if GetCurrentKeyBoardFocus then
        return GetCurrentKeyBoardFocus()
    end
    return nil
end

function IF:GetContextKind()
    if IsShown(_G.QuestFrameRewardPanel) then
        return "quest-reward"
    elseif IsShown(_G.QuestFrameProgressPanel) then
        return "quest-progress"
    elseif IsShown(_G.QuestFrameDetailPanel) then
        return "quest-detail"
    elseif IsShown(_G.GossipFrameGreetingPanel) and IsShown(_G.GossipFrame) then
        return "gossip"
    elseif IsShown(_G.QuestFrameGreetingPanel) and IsShown(_G.QuestFrame) then
        return "quest-greeting"
    elseif IsShown(_G.GossipFrame) then
        return "gossip"
    elseif IsShown(_G.QuestFrame) then
        return "quest"
    end
    return "none"
end

local function ClearArray(array)
    for index = #array, 1, -1 do
        array[index] = nil
    end
    return array
end

local function ClearMap(map)
    for key in pairs(map) do
        map[key] = nil
    end
    return map
end

local function CollectNamedButtons(prefix, maxCount, frames)
    frames = frames or {}
    for index = 1, maxCount do
        local frame = _G[prefix .. tostring(index)]
        if frame and IsVisible(frame) then
            local text = frame.GetText and frame:GetText() or nil
            if text and tostring(text) ~= "" then
                frames[#frames + 1] = frame
            end
        end
    end
    return frames
end

function IF:GetRewardChoiceFrames(frames, seen)
    frames = frames or {}
    if not IsShown(_G.QuestFrameRewardPanel) then
        return frames
    end

    local wanted = 0
    if GetNumQuestChoices then
        wanted = tonumber(GetNumQuestChoices() or 0) or 0
    end
    if wanted <= 0 then
        return frames
    end

    seen = seen or {}

    local legacyMax = tonumber(_G.MAX_NUM_ITEMS or 10) or 10
    legacyMax = math.max(legacyMax, wanted)
    for index = 1, legacyMax do
        local frame = _G["QuestInfoItem" .. tostring(index)]
        if frame and IsVisible(frame) and frame.type == "choice" and not seen[frame] then
            frames[#frames + 1] = frame
            seen[frame] = true
            if #frames >= wanted then
                return frames
            end
        end
    end

    for index = 1, wanted do
        local frame = _G["QuestInfoRewardsFrameQuestInfoItem" .. tostring(index)]
        if frame and IsVisible(frame) and (frame.type == nil or frame.type == "choice") and not seen[frame] then
            frames[#frames + 1] = frame
            seen[frame] = true
        end
    end

    return frames
end

function IF:GetStandardOptionFrames(kind, frames, seen)
    frames = frames or {}
    if kind == "quest-reward" then
        return self:GetRewardChoiceFrames(frames, seen)
    elseif kind == "gossip" then
        return CollectNamedButtons("GossipTitleButton", 32, frames)
    elseif kind == "quest-greeting" then
        return CollectNamedButtons("QuestTitleButton", 32, frames)
    end
    return frames
end

function IF:GetContextSignature(kind, targets)
    local names = { tostring(kind or "none") }
    for index = 1, #targets do
        local frame = targets[index]
        local name = frame and frame.GetName and frame:GetName() or nil
        table.insert(names, tostring(name or index))
    end
    return table.concat(names, "|")
end

function IF:DescribeContext(kind)
    local labels = {
        ["none"] = "No supported interaction",
        ["gossip"] = "Gossip menu",
        ["quest-greeting"] = "Quest greeting list",
        ["quest-detail"] = "Quest detail",
        ["quest-progress"] = "Quest progress",
        ["quest-reward"] = "Quest rewards",
        ["quest"] = "Quest frame",
        ["custom"] = "Custom interaction buttons",
    }
    return labels[kind] or tostring(kind)
end

function IF:PrintInteractionContext()
    local context = self.interactionContext or { kind = "none", targets = {} }
    local count = #(context.targets or {})
    self:Print("context: " .. self:DescribeContext(context.kind) .. "; selectable entries: " .. tostring(count) .. ".", true)
    if context.kind == "quest-reward" then
        self:Print("reward choices detected: " .. tostring(count) .. " (manual selection; completion remains a separate action).", true)
    end
    if self.currentNPC then
        self:Print("NPC: " .. tostring(self.currentNPC.name) .. (self.currentNPC.id and (" (ID " .. tostring(self.currentNPC.id) .. ")") or ""), true)
    end
    if self.lastInteractionAction then
        self:Print("last manual action: " .. tostring(self.lastInteractionAction), true)
    end
    if self.lastAutomationDecision then
        self:Print("last automation decision: " .. tostring(self.lastAutomationDecision), true)
    end
end

function IF:RecordInteractionAction(text)
    self.lastInteractionAction = tostring(text or "")
    self:Debug(self.lastInteractionAction)
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:CreateFeedbackFrame()
    if self.feedbackFrame then
        return
    end

    local frame = CreateFrame("Frame", "InteractionFrameSelectionFeedback", UIParent)
    frame:SetFrameStrata("TOOLTIP")
    frame:Hide()
    frame.elapsed = 0

    local texture = frame:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints(frame)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    local r, g, b, a = self:GetAppearanceColor("highlightColor")
    texture:SetVertexColor(r, g, b, a or 0.30)
    frame.texture = texture

    frame:SetScript("OnUpdate", function(selfFrame, elapsed)
        selfFrame.elapsed = (selfFrame.elapsed or 0) + elapsed
        local alpha = 1 - (selfFrame.elapsed / 0.35)
        if alpha <= 0 then
            selfFrame:Hide()
            selfFrame:SetAlpha(1)
            return
        end
        selfFrame:SetAlpha(alpha)
    end)

    self.feedbackFrame = frame
end

function IF:RefreshVisualStyle()
    local labelR, labelG, labelB = self:GetAppearanceColor("labelColor")
    if self.keyLabels then
        for _, label in pairs(self.keyLabels) do
            label:SetTextColor(labelR, labelG, labelB)
        end
    end

    if self.feedbackFrame and self.feedbackFrame.texture then
        local r, g, b, a = self:GetAppearanceColor("highlightColor")
        self.feedbackFrame.texture:SetVertexColor(r, g, b, a or 0.30)
    end

    if self.vendorHintFrame then
        local r, g, b, a = self:GetAppearanceColor("highlightColor")
        self.vendorHintFrame:SetBackdropBorderColor(r, g, b, a or 1)
        if self.vendorHintFrame.sparkles then
            for _, sparkle in ipairs(self.vendorHintFrame.sparkles) do
                sparkle:SetVertexColor(r, g, b, 1)
            end
        end
        if self.vendorHintFrame.label then
            local lr, lg, lb = self:GetAppearanceColor("labelColor")
            self.vendorHintFrame.label:SetTextColor(lr, lg, lb)
        end
    end

    if self.rewardValueLabels then
        for _, label in pairs(self.rewardValueLabels) do
            label:SetTextColor(labelR, labelG, labelB)
        end
    end
end

function IF:FlashFrame(target)
    if not self.db or not self.db.input or not self.db.input.showSelectionFeedback or (self.IsVisualCompatibilityMode and self:IsVisualCompatibilityMode()) then
        return
    end
    if not target then
        return
    end
    self:CreateFeedbackFrame()
    self.feedbackFrame:ClearAllPoints()
    self.feedbackFrame:SetAllPoints(target)
    self.feedbackFrame.elapsed = 0
    self.feedbackFrame:SetAlpha(1)
    self.feedbackFrame:Show()
end

function IF:ClickInteractionFrame(target, description)
    if not target or not IsVisible(target) then
        self:RecordInteractionAction((description or "Action") .. " skipped: target is not visible")
        return false
    end
    if not FrameIsEnabled(target) then
        self:RecordInteractionAction((description or "Action") .. " skipped: target is disabled")
        return false
    end
    if self:GetCurrentKeyboardFocus() then
        self:RecordInteractionAction((description or "Action") .. " skipped while typing")
        return false
    end
    if not target.Click then
        self:RecordInteractionAction((description or "Action") .. " skipped: target is not clickable")
        return false
    end

    self:FlashFrame(target)
    target:Click()
    self:RecordInteractionAction(description or "Clicked interaction control")
    return true
end

function IF:ExecuteOption(index)
    local context = self.interactionContext or { targets = {} }
    local target = context.targets and context.targets[index] or nil
    if not target then
        self:RecordInteractionAction("Option " .. tostring(index) .. " unavailable in " .. self:DescribeContext(context.kind))
        return false
    end

    local text = target.GetText and target:GetText() or nil
    local description
    if context.kind == "quest-reward" then
        description = "Selected quest reward " .. tostring(index)
    else
        description = "Selected option " .. tostring(index)
        if text and text ~= "" then
            description = description .. ": " .. tostring(text)
        end
    end
    return self:ClickInteractionFrame(target, description)
end

local function FirstClickableFrame(names)
    for _, name in ipairs(names) do
        local frame = _G[name]
        if frame and IsVisible(frame) and FrameIsEnabled(frame) then
            return frame, name
        end
    end
    return nil, nil
end

function IF:ExecuteAdvance()
    local frame, name = FirstClickableFrame({
        "QuestFrameAcceptButton",
        "QuestFrameCompleteButton",
        "QuestFrameCompleteQuestButton",
    })

    if not frame then
        self:RecordInteractionAction("Advance unavailable in " .. self:DescribeContext((self.interactionContext or {}).kind))
        return false
    end

    local labels = {
        QuestFrameAcceptButton = "Accepted quest",
        QuestFrameCompleteButton = "Advanced completed quest",
        QuestFrameCompleteQuestButton = "Completed quest turn-in",
    }
    return self:ClickInteractionFrame(frame, labels[name] or "Advanced quest interaction")
end

function IF:ExecuteAction(action)
    if not self:IsEnabled() or not self.db.input.enabled then
        return false
    end
    if self.bindingCaptureActive then
        return false
    end
    if self:GetCurrentKeyboardFocus() then
        return false
    end

    local now = GetTime and GetTime() or 0
    local cooldown = self:GetInteractionKeyCooldown()
    if cooldown > 0 and self.lastInteractionKeyTime and (now - self.lastInteractionKeyTime) < cooldown then
        return false
    end

    local acted = false
    if action == "advance" then
        acted = self:ExecuteAdvance()
    else
        local number = string.match(tostring(action), "^option(%d+)$")
        if number then acted = self:ExecuteOption(tonumber(number)) end
    end
    if acted then self.lastInteractionKeyTime = now end
    return acted
end

function IF:SetBindingCaptureActive(active)
    self.bindingCaptureActive = active and true or false
    self:MarkBindingsDirty()
end

function IF:CreateBindingButtons()
    self.bindingButtonsRuntime = self.bindingButtonsRuntime or {}
    if not self.bindingOwner then
        self.bindingOwner = CreateFrame("Frame", "InteractionFrameBindingOwner", UIParent)
    end
end

function IF:GetOrCreateBindingButton(action)
    self:CreateBindingButtons()
    if self.bindingButtonsRuntime[action] then
        return self.bindingButtonsRuntime[action]
    end
    local safeAction = string.gsub(action, "[^%w]", "")
    local name = "InteractionFrameBindingButton" .. safeAction
    local button = CreateFrame("Button", name, UIParent)
    button:SetWidth(1)
    button:SetHeight(1)
    button:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
    button:SetAlpha(0)
    button:EnableMouse(false)
    button:Show()
    button:SetScript("OnClick", function()
        IF:ExecuteAction(action)
    end)
    self.bindingButtonsRuntime[action] = button
    return button
end

function IF:IsActionRelevant(action)
    if action == "advance" then
        local frame = FirstClickableFrame({
            "QuestFrameAcceptButton",
            "QuestFrameCompleteButton",
            "QuestFrameCompleteQuestButton",
        })
        return frame ~= nil
    end

    local number = string.match(tostring(action), "^option(%d+)$")
    if not number then
        return false
    end

    local index = tonumber(number)
    return self.interactionContext
        and self.interactionContext.targets
        and self.interactionContext.targets[index] ~= nil
end

function IF:ClearContextBindings()
    if self.bindingOwner and ClearOverrideBindings then
        if InCombatLockdown and InCombatLockdown() then
            self.bindingsNeedCombatRefresh = true
            return
        end
        ClearOverrideBindings(self.bindingOwner)
    end
    self.contextBindingsApplied = false
end

function IF:CanApplyContextBindings()
    if not self:IsEnabled() or not self.db or not self.db.input or not self.db.input.enabled then
        return false
    end
    if self.bindingCaptureActive then
        return false
    end
    if self:GetCurrentKeyboardFocus() then
        return false
    end
    if not self.interactionContext or self.interactionContext.kind == "none" then
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    if not SetOverrideBindingClick and not SetOverrideBinding then
        return false
    end
    return true
end

function IF:ApplyContextBindings()
    self:ClearContextBindings()

    if not self:CanApplyContextBindings() then
        return
    end

    self:CreateBindingButtons()
    local applied = 0
    for _, action in ipairs(ACTION_ORDER) do
        if self:IsActionRelevant(action) then
            local button = self:GetOrCreateBindingButton(action)
            local seen = {}
            for _, key in ipairs(self:GetActionBindings(action)) do
                if key and key ~= "" and not seen[key] then
                    seen[key] = true
                    if SetOverrideBindingClick then
                        SetOverrideBindingClick(self.bindingOwner, true, key, button:GetName(), "LeftButton")
                        applied = applied + 1
                    elseif SetOverrideBinding then
                        SetOverrideBinding(self.bindingOwner, true, key, "CLICK " .. button:GetName() .. ":LeftButton")
                        applied = applied + 1
                    end
                end
            end
        end
    end

    self.contextBindingsApplied = applied > 0
    self.bindingsDirty = false
    self:Debug("applied " .. tostring(applied) .. " contextual bindings for " .. self:DescribeContext(self.interactionContext.kind) .. ".")
end

function IF:MarkBindingsDirty()
    self.bindingsDirty = true
    if self.RefreshInteractionState then
        self:RefreshInteractionState(true)
    end
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:GetOrCreateKeyLabel(target)
    self.keyLabels = self.keyLabels or {}
    if self.keyLabels[target] then
        return self.keyLabels[target]
    end

    local label = target:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPRIGHT", target, "TOPRIGHT", -3, -2)
    local r, g, b = self:GetAppearanceColor("labelColor")
    label:SetTextColor(r, g, b)
    label:SetJustifyH("RIGHT")
    label:Hide()
    self.keyLabels[target] = label
    return label
end

function IF:HideAllKeyLabels()
    if not self.keyLabels then
        return
    end
    for _, label in pairs(self.keyLabels) do
        label:Hide()
    end
end

function IF:RefreshKeyLabels()
    self:HideAllKeyLabels()
    if not self:IsEnabled() or not self.db.input.enabled or not self.db.input.showKeyLabels or (self.IsVisualCompatibilityMode and self:IsVisualCompatibilityMode()) then
        return
    end
    local context = self.interactionContext
    if not context or not context.targets then
        return
    end

    for index = 1, math.min(#context.targets, MAX_INTERACTION_SLOTS) do
        local action = "option" .. tostring(index)
        local keys = self:GetActionBindings(action)
        if #keys > 0 then
            local parts = {}
            for keyIndex = 1, math.min(#keys, 2) do
                table.insert(parts, self:AbbreviateKeyForLabel(keys[keyIndex]))
            end
            local label = self:GetOrCreateKeyLabel(context.targets[index])
            label:SetText("[" .. table.concat(parts, "/") .. "]")
            label:Show()
        end
    end
end

function IF:StopInteractionFocusWatch()
    if self.interactionFocusWatch then
        self.interactionFocusWatch:SetScript("OnUpdate", nil)
        self.interactionFocusWatch.elapsed = 0
    end
end

function IF:UpdateInteractionFocusWatch(kind)
    if kind == "none" then
        self:StopInteractionFocusWatch()
        return
    end
    local watch = self.interactionFocusWatch
    if not watch then
        watch = CreateFrame("Frame", "InteractionFrameFocusWatch", UIParent)
        self.interactionFocusWatch = watch
    end
    if watch.GetScript and watch:GetScript("OnUpdate") then return end
    watch.elapsed = 0
    watch:SetScript("OnUpdate", function(selfFrame, elapsed)
        selfFrame.elapsed = (selfFrame.elapsed or 0) + (elapsed or 0)
        if selfFrame.elapsed < 0.25 then return end
        selfFrame.elapsed = 0
        local focus = IF:GetCurrentKeyboardFocus() and true or false
        if focus ~= IF.lastFocusState then
            IF.bindingsDirty = true
            IF:RefreshInteractionState(true)
        end
    end)
end

function IF:RefreshInteractionState(force)
    if not self.db then
        return
    end

    self.interactionContext = self.interactionContext or { kind = "none", targets = {} }
    self.interactionSeenScratch = self.interactionSeenScratch or {}
    local targets = ClearArray(self.interactionContext.targets)
    local seen = ClearMap(self.interactionSeenScratch)

    local kind = self:GetContextKind()
    self:GetStandardOptionFrames(kind, targets, seen)
    for _, target in ipairs(targets) do
        seen[target] = true
    end
    self.interactionCustomScratch = self.interactionCustomScratch or {}
    local custom = ClearArray(self.interactionCustomScratch)
    self:GetVisibleCustomAdapterFrames(custom)
    for _, target in ipairs(custom) do
        if not seen[target] then
            targets[#targets + 1] = target
            seen[target] = true
        end
    end
    if kind == "none" and #targets > 0 then kind = "custom" end
    self:UpdateInteractionFocusWatch(kind)
    local signature = self:GetContextSignature(kind, targets)
    local focus = self:GetCurrentKeyboardFocus()
    local focusState = focus and true or false

    local changed = force or signature ~= self.lastContextSignature or focusState ~= self.lastFocusState or self.bindingsDirty

    self.interactionContext.kind = kind

    if changed then
        self.lastContextSignature = signature
        self.lastFocusState = focusState
        self:RefreshKeyLabels()
        self:ApplyContextBindings()
        if self.RefreshOptions then
            self:RefreshOptions()
        end
    end
end

function IF:ResetInteractionRuntime()
    self:StopInteractionRefreshPulse()
    self:StopInteractionFocusWatch()
    self:ClearContextBindings()
    self:HideAllKeyLabels()
    self.lastContextSignature = nil
    self.lastFocusState = nil
    self.bindingsDirty = true
    self.lastInteractionAction = nil
    self.lastInteractionKeyTime = nil
    self:RefreshInteractionState(true)
end

local INTERACTION_REFRESH_INTERVALS = { 0.06, 0.16, 0.32 }

function IF:StopInteractionRefreshPulse()
    if self.interactionPulseFrame then
        self.interactionPulseFrame:SetScript("OnUpdate", nil)
        self.interactionPulseFrame.elapsed = 0
        self.interactionPulseFrame.step = 1
    end
end

function IF:ScheduleInteractionRefreshPulse()
    local pulse = self.interactionPulseFrame
    if not pulse then
        pulse = CreateFrame("Frame", "InteractionFrameInteractionPulse", UIParent)
        self.interactionPulseFrame = pulse
    end
    pulse.elapsed = 0
    pulse.step = 1
    pulse:SetScript("OnUpdate", function(selfFrame, elapsed)
        selfFrame.elapsed = (selfFrame.elapsed or 0) + (elapsed or 0)
        local wait = INTERACTION_REFRESH_INTERVALS[selfFrame.step or 1]
        if not wait then
            IF:StopInteractionRefreshPulse()
            return
        end
        if selfFrame.elapsed < wait then
            return
        end
        selfFrame.elapsed = 0
        selfFrame.step = (selfFrame.step or 1) + 1
        IF:RefreshInteractionState(false)
        if not INTERACTION_REFRESH_INTERVALS[selfFrame.step] then
            IF:StopInteractionRefreshPulse()
        end
    end)
end

function IF:InitializeInteraction()
    if self.interactionInitialized then
        return
    end
    self.interactionInitialized = true
    self.bindingsDirty = true
    -- Binding buttons and the selection feedback frame are created on first use instead
    -- of at login. With no active interaction, InteractionFrame owns only its event frame.
    self:RefreshVisualStyle()

    if QuestFrame and QuestFrame.HookScript and not self.questScrollHooked then
        QuestFrame:HookScript("OnMouseWheel", function(_, delta)
            IF:ScrollVisibleQuestText(delta)
        end)
        self.questScrollHooked = true
    end
    self:RefreshQuestScrolling()

    local eventFrame = CreateFrame("Frame", "InteractionFrameInteractionEvents", UIParent)
    self.interactionEventFrame = eventFrame
    local events = {
        "GOSSIP_SHOW",
        "GOSSIP_CLOSED",
        "QUEST_GREETING",
        "QUEST_DETAIL",
        "QUEST_PROGRESS",
        "QUEST_COMPLETE",
        "QUEST_FINISHED",
        "PLAYER_REGEN_ENABLED",
    }
    for _, eventName in ipairs(events) do
        eventFrame:RegisterEvent(eventName)
    end
    eventFrame:SetScript("OnEvent", function(_, eventName)
        IF:Debug("interaction event: " .. tostring(eventName))
        IF.bindingsDirty = true
        IF:RefreshInteractionState(true)
        if eventName == "GOSSIP_SHOW" or eventName == "QUEST_GREETING" or eventName == "QUEST_DETAIL"
            or eventName == "QUEST_PROGRESS" or eventName == "QUEST_COMPLETE" then
            IF:ScheduleInteractionRefreshPulse()
        else
            IF:StopInteractionRefreshPulse()
        end
    end)

    self:RefreshInteractionState(true)
end
