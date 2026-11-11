-- InteractionFrame - conservative gossip-menu enhancements
-- Adds InteractionFrame-owned utility controls and optional overlay themes without
-- replacing or recoloring Blizzard quest/gossip text, icons, or status indicators.

local IF = _G.InteractionFrame
if not IF then
    return
end

local THEME_ORDER = { "native", "accent", "dark", "contrast" }
local THEME_LABELS = {
    native = "Blizzard Native",
    accent = "Accent Border",
    dark = "Dark Accent",
    contrast = "High Contrast",
}

local function IsShown(frame)
    return frame and frame.IsShown and frame:IsShown()
end

local function IsVisible(frame)
    return frame and frame.IsVisible and frame:IsVisible()
end

local function StandardGossipButtonCount()
    local count = 0
    for index = 1, 32 do
        local button = _G["GossipTitleButton" .. tostring(index)]
        if button and IsVisible(button) then
            local text = button.GetText and button:GetText() or nil
            if text and tostring(text) ~= "" then
                count = count + 1
            end
        end
    end
    return count
end

function IF:IsStandardGossipEnhancementLayout()
    if not IsShown(_G.GossipFrame) or not IsShown(_G.GossipFrameGreetingPanel) then
        return false
    end
    -- Do not attach enhancements to frames we cannot recognize as the normal
    -- Wrath gossip-option layout. This intentionally errs on the safe side.
    return StandardGossipButtonCount() > 0
end

function IF:GetGossipTheme()
    if not self.db or not self.db.gossip then
        return "native"
    end
    local theme = tostring(self.db.gossip.theme or "native")
    if not THEME_LABELS[theme] then
        theme = "native"
    end
    return theme
end

function IF:GetGossipThemeLabel(theme)
    theme = theme or self:GetGossipTheme()
    return THEME_LABELS[theme] or THEME_LABELS.native
end

function IF:SetGossipTheme(theme)
    if not self.db or not self.db.gossip then
        return
    end
    theme = tostring(theme or "native")
    if not THEME_LABELS[theme] then
        theme = "native"
    end
    self.db.gossip.theme = theme
    self:RefreshGossipEnhancements(true)
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:CycleGossipTheme()
    local current = self:GetGossipTheme()
    local nextTheme = THEME_ORDER[1]
    for index, theme in ipairs(THEME_ORDER) do
        if theme == current then
            nextTheme = THEME_ORDER[(index % #THEME_ORDER) + 1]
            break
        end
    end
    self:SetGossipTheme(nextTheme)
    return nextTheme
end

function IF:GetGossipDockSide()
    local side = self.db and self.db.gossip and tostring(self.db.gossip.dockSide or "right") or "right"
    if side ~= "left" and side ~= "right" then
        side = "right"
    end
    return side
end

function IF:GetGossipDockSideLabel()
    return self:GetGossipDockSide() == "left" and "Left side" or "Right side"
end

function IF:CycleGossipDockSide()
    if not self.db or not self.db.gossip then
        return "right"
    end
    self.db.gossip.dockSide = self:GetGossipDockSide() == "right" and "left" or "right"
    self:PositionGossipUtilityDock()
    if self.RefreshOptions then
        self:RefreshOptions()
    end
    return self.db.gossip.dockSide
end

function IF:SetGossipUtilityDockEnabled(enabled)
    if not self.db or not self.db.gossip then
        return
    end
    self.db.gossip.utilityDock = enabled and true or false
    self:RefreshGossipEnhancements(true)
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:IsInteractionAutomationPaused()
    return self.runtimeAutomationPaused and true or false
end

function IF:SetInteractionAutomationPaused(paused)
    self.runtimeAutomationPaused = paused and true or false
    if self.RefreshGossipUtilityDock then
        self:RefreshGossipUtilityDock()
    end
    if self.RefreshOptions then
        self:RefreshOptions()
    end
    if paused then
        self:Print("automation paused until you resume it or reload the UI.", true)
    else
        self:Print("automation resumed.", true)
    end
end

function IF:ToggleInteractionAutomationPause()
    self:SetInteractionAutomationPaused(not self:IsInteractionAutomationPaused())
    return self:IsInteractionAutomationPaused()
end

local function AddTooltip(button, title, text)
    button:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title or "InteractionFrame", 1, 0.82, 0)
        if text and text ~= "" then
            GameTooltip:AddLine(text, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

function IF:CreateGossipThemeOverlay()
    if self.gossipThemeOverlay or not _G.GossipFrame then
        return self.gossipThemeOverlay
    end

    local overlay = CreateFrame("Frame", "InteractionFrameGossipThemeOverlay", _G.GossipFrame)
    overlay:SetAllPoints(_G.GossipFrame)
    overlay:EnableMouse(false)
    if overlay.SetFrameLevel and _G.GossipFrame.GetFrameLevel then
        overlay:SetFrameLevel(_G.GossipFrame:GetFrameLevel() or 1)
    end
    overlay:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    local strip = overlay:CreateTexture(nil, "OVERLAY")
    strip:SetTexture("Interface\\Buttons\\WHITE8X8")
    strip:SetPoint("TOPLEFT", overlay, "TOPLEFT", 10, -7)
    strip:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", -10, -7)
    strip:SetHeight(3)
    overlay.accentStrip = strip

    overlay:Hide()
    self.gossipThemeOverlay = overlay
    return overlay
end

function IF:CreateGossipUtilityDock()
    if self.gossipUtilityDock or not _G.GossipFrame then
        return self.gossipUtilityDock
    end

    local dock = CreateFrame("Frame", "InteractionFrameGossipUtilityDock", UIParent)
    dock:SetWidth(82)
    dock:SetHeight(82)
    dock:SetFrameStrata("DIALOG")
    dock:EnableMouse(true)
    dock:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    dock:SetBackdropColor(0.04, 0.04, 0.04, 0.94)

    local rules = CreateFrame("Button", nil, dock, "UIPanelButtonTemplate")
    rules:SetWidth(70)
    rules:SetHeight(21)
    rules:SetPoint("TOP", dock, "TOP", 0, -6)
    rules:SetText("NPC Rules")
    rules:SetScript("OnClick", function()
        if IF.SelectCurrentNPCRule then
            IF:SelectCurrentNPCRule()
        end
        IF:ShowOptions("NPC Rules")
    end)
    AddTooltip(rules, "NPC Rules", "Open the current NPC directly in InteractionFrame's NPC Rules workspace.")

    local pause = CreateFrame("Button", nil, dock, "UIPanelButtonTemplate")
    pause:SetWidth(70)
    pause:SetHeight(21)
    pause:SetPoint("TOP", rules, "BOTTOM", 0, -2)
    pause:SetScript("OnClick", function()
        IF:ToggleInteractionAutomationPause()
    end)
    AddTooltip(pause, "Pause automation", "Temporarily pause automatic InteractionFrame actions without changing your saved automation settings. Manual contextual keys still work.")

    local options = CreateFrame("Button", nil, dock, "UIPanelButtonTemplate")
    options:SetWidth(70)
    options:SetHeight(21)
    options:SetPoint("TOP", pause, "BOTTOM", 0, -2)
    options:SetText("Options")
    options:SetScript("OnClick", function()
        IF:ShowOptions("Overview")
    end)
    AddTooltip(options, "InteractionFrame", "Open the main InteractionFrame configuration window.")

    dock.rulesButton = rules
    dock.pauseButton = pause
    dock.optionsButton = options
    dock:Hide()
    self.gossipUtilityDock = dock
    self:PositionGossipUtilityDock()
    return dock
end

function IF:PositionGossipUtilityDock()
    local dock = self.gossipUtilityDock
    if not dock or not _G.GossipFrame then
        return
    end
    dock:ClearAllPoints()
    if self:GetGossipDockSide() == "left" then
        dock:SetPoint("TOPRIGHT", _G.GossipFrame, "TOPLEFT", -4, -56)
    else
        dock:SetPoint("TOPLEFT", _G.GossipFrame, "TOPRIGHT", 4, -56)
    end
end

function IF:RefreshGossipUtilityDock()
    local show = self:IsEnabled()
        and not (self.IsVisualCompatibilityMode and self:IsVisualCompatibilityMode())
        and self.db and self.db.gossip and self.db.gossip.utilityDock
        and self:IsStandardGossipEnhancementLayout()

    if not show then
        if self.gossipUtilityDock then self.gossipUtilityDock:Hide() end
        return
    end

    local dock = self:CreateGossipUtilityDock()
    if not dock then
        return
    end

    self:PositionGossipUtilityDock()
    if dock.pauseButton then
        local automationOn = self.db.automation and self.db.automation.enabled
        if not automationOn then
            dock.pauseButton:SetText("Auto Off")
            dock.pauseButton:Disable()
        else
            dock.pauseButton:Enable()
            dock.pauseButton:SetText(self:IsInteractionAutomationPaused() and "Resume Auto" or "Pause Auto")
        end
    end

    local theme = self:GetGossipTheme()
    local r, g, b = self:GetAppearanceColor("themeAccentColor")
    if theme == "native" then
        dock:SetBackdropBorderColor(1, 1, 1, 1)
        dock:SetBackdropColor(0.04, 0.04, 0.04, 0.94)
    else
        dock:SetBackdropBorderColor(r, g, b, 0.95)
        if theme == "dark" then
            dock:SetBackdropColor(0.01, 0.01, 0.01, 0.98)
        elseif theme == "contrast" then
            dock:SetBackdropColor(0.00, 0.00, 0.00, 1.00)
        else
            dock:SetBackdropColor(0.04, 0.04, 0.04, 0.96)
        end
    end
    dock:Show()
end

function IF:RefreshGossipThemeOverlay()
    local theme = self:GetGossipTheme()
    local show = self:IsEnabled()
        and not (self.IsVisualCompatibilityMode and self:IsVisualCompatibilityMode())
        and theme ~= "native"
        and self:IsStandardGossipEnhancementLayout()
    if not show then
        if self.gossipThemeOverlay then self.gossipThemeOverlay:Hide() end
        return
    end

    local overlay = self:CreateGossipThemeOverlay()
    if not overlay then
        return
    end

    local r, g, b = self:GetAppearanceColor("themeAccentColor")
    overlay:SetBackdropBorderColor(r, g, b, theme == "contrast" and 1.0 or 0.90)
    -- Theme overlays deliberately do not tint the native gossip contents.
    overlay:SetBackdropColor(0, 0, 0, 0)
    if overlay.accentStrip then
        overlay.accentStrip:SetVertexColor(r, g, b, theme == "contrast" and 1.0 or (theme == "dark" and 0.90 or 0.72))
        overlay.accentStrip:SetHeight(theme == "contrast" and 5 or (theme == "dark" and 4 or 3))
    end
    overlay:Show()
end

function IF:RefreshGossipEnhancements(force)
    if not self.db then
        return
    end
    self:RefreshGossipThemeOverlay()
    self:RefreshGossipUtilityDock()
end

function IF:ResetGossipEnhancementRuntime()
    self.runtimeAutomationPaused = false
    if self.gossipUtilityDock then self.gossipUtilityDock:Hide() end
    if self.gossipThemeOverlay then self.gossipThemeOverlay:Hide() end
end

function IF:InitializeGossipEnhancements()
    if self.gossipEnhancementsInitialized then
        return
    end
    self.gossipEnhancementsInitialized = true
    self.runtimeAutomationPaused = false

    -- Theme/dock frames are created on the first gossip window that actually needs them.
    -- Default/native gameplay therefore pays only for this small event frame at login.
    local frame = CreateFrame("Frame", "InteractionFrameGossipEnhancementEvents", UIParent)
    self.gossipEnhancementEventFrame = frame
    frame:RegisterEvent("GOSSIP_SHOW")
    frame:RegisterEvent("GOSSIP_CLOSED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:SetScript("OnEvent", function(_, eventName)
        if eventName == "GOSSIP_CLOSED" then
            if IF.gossipUtilityDock then IF.gossipUtilityDock:Hide() end
            if IF.gossipThemeOverlay then IF.gossipThemeOverlay:Hide() end
            return
        end
        IF:RefreshGossipEnhancements(true)
    end)

end
