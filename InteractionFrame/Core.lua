-- InteractionFrame - core initialization
-- Target client: World of Warcraft 3.3.5a (Interface 30300)
-- Independent implementation informed by compatibility research; reference addons are not bundled.

local addonName = ...
local IF = _G.InteractionFrame or {}
_G.InteractionFrame = IF

IF.name = addonName or "InteractionFrame"
IF.version = "1.14.001"
IF.clientVersion = "WotLK 3.3.5a"
IF.initialized = false

local defaults = {
    schemaVersion = 14,
    enabled = true,
    window = {
        width = 790,
        height = 535,
    },
    general = {
        showStatusMessages = true,
        visualCompatibilityMode = false,
    },
    input = {
        enabled = true,
        showKeyLabels = true,
        showSelectionFeedback = true,
        scrollQuestText = false,
        keyCooldown = 0.20,
        customAdapters = {},
        secondaryBindings = {},
        bindings = {
            option1 = "1",
            option2 = "2",
            option3 = "3",
            option4 = "4",
            option5 = "5",
            option6 = "6",
            option7 = "7",
            option8 = "8",
            option9 = "9",
            option10 = "",
            option11 = "",
            option12 = "",
            option13 = "",
            option14 = "",
            option15 = "",
            option16 = "",
            option17 = "",
            option18 = "",
            option19 = "",
            option20 = "",
            advance = "SPACE",
        },
    },
    automation = {
        enabled = false,
        acceptQuests = false,
        acceptTrivialQuests = false,
        turnInQuests = false,
        simpleGossip = false,
        dryRun = false,
        showActionFeedback = true,
        globalPriority = {
            "completedQuest",
            "availableQuest",
            "vendor",
            "trainer",
            "taxi",
            "banker",
            "auctioneer",
            "stablemaster",
            "battlemaster",
            "binder",
            "healer",
            "petition",
            "tabard",
            "gossip",
        },
    },
    safety = {
        modifierMode = "suppress",
        modifierKey = "SHIFT",
        suppressModifier = "SHIFT", -- legacy compatibility for v1.10 profiles
        excludedNPCs = {},
    },
    rewards = {
        highlightBestVendor = false,
        animateBestVendor = true,
        animationSpeed = "normal",
        animationIntensity = "normal",
        showVendorValues = false,
    },
    npcRules = {
        rules = {},
        recent = {},
        autoSave = false,
        defaultUnknownPolicy = "inherit",
        alternatingRows = true,
        moveFlash = true,
    },
    questRules = {
        rules = {},
        recent = {},
        requirements = {},
    },
    profileStore = {
        active = "Default",
        items = {},
    },
    diagnostics = {
        debug = false,
    },
    appearance = {
        theme = "native",
        labelColor = { r = 1.00, g = 0.82, b = 0.00 },
        highlightColor = { r = 1.00, g = 0.82, b = 0.00, a = 0.30 },
        themeAccentColor = { r = 0.62, g = 0.36, b = 0.92, a = 0.95 },
    },
    gossip = {
        utilityDock = true,
        dockSide = "right",
        theme = "native",
    },
}

IF.defaults = defaults

local function CopyDefaults(source)
    local result = {}
    for key, value in pairs(source) do
        if type(value) == "table" then
            result[key] = CopyDefaults(value)
        else
            result[key] = value
        end
    end
    return result
end

local function MergeMissingValues(target, source)
    for key, value in pairs(source) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            MergeMissingValues(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

function IF:CopyTable(source)
    if type(source) ~= "table" then
        return source
    end
    local result = {}
    for key, value in pairs(source) do
        if type(value) == "table" then
            result[key] = self:CopyTable(value)
        else
            result[key] = value
        end
    end
    return result
end

function IF:Print(message, force)
    if not force and self.db and self.db.general and not self.db.general.showStatusMessages then
        return
    end

    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffInteractionFrame:|r " .. tostring(message))
    end
end

function IF:Debug(message)
    if self.db and self.db.diagnostics and self.db.diagnostics.debug then
        self:Print("[Debug] " .. tostring(message), true)
    end
end

function IF:IsEnabled()
    return self.db ~= nil and self.db.enabled == true
end


function IF:IsVisualCompatibilityMode()
    return self.db ~= nil and self.db.general ~= nil and self.db.general.visualCompatibilityMode == true
end

function IF:SetVisualCompatibilityMode(enabled, quiet)
    if not self.db or not self.db.general then
        return
    end

    self.db.general.visualCompatibilityMode = enabled and true or false

    if self:IsVisualCompatibilityMode() then
        if self.HideAllKeyLabels then self:HideAllKeyLabels() end
        if self.feedbackFrame then self.feedbackFrame:Hide() end
        if self.HideVendorRewardHint then self:HideVendorRewardHint() end
        if self.gossipUtilityDock then self.gossipUtilityDock:Hide() end
        if self.gossipThemeOverlay then self.gossipThemeOverlay:Hide() end
    else
        if self.RefreshInteractionState then self:RefreshInteractionState(true) end
        if self.RefreshVendorRewardHint then self:RefreshVendorRewardHint(true) end
        if self.RefreshGossipEnhancements then self:RefreshGossipEnhancements(true) end
    end

    if self.RefreshOptions then self:RefreshOptions() end
    if self.SaveActiveProfile then self:SaveActiveProfile() end

    if not quiet then
        if self:IsVisualCompatibilityMode() then
            self:Print("visual compatibility mode enabled. InteractionFrame overlays are hidden; manual keys and automation still work.", true)
        else
            self:Print("visual compatibility mode disabled. InteractionFrame visual enhancements are available again.", true)
        end
    end
end

local RESET_SECTION_MAP = {
    general = { "general" },
    input = { "input" },
    automation = { "automation", "safety" },
    npc = { "npcRules" },
    quests = { "questRules" },
    rewards = { "rewards" },
    appearance = { "appearance", "gossip" },
    diagnostics = { "diagnostics" },
}

local RESET_SECTION_LABELS = {
    general = "General preferences",
    input = "Contextual keys and labels",
    automation = "Automation and safety",
    npc = "NPC Rules",
    quests = "Quest Rules",
    rewards = "Reward Assistance",
    appearance = "Appearance and Gossip Menu",
    diagnostics = "Diagnostics",
}

function IF:GetResetSectionLabel(section)
    return RESET_SECTION_LABELS[section] or tostring(section or "settings")
end

function IF:ResetSettingsSection(section)
    local keys = RESET_SECTION_MAP[section]
    if not self.db or not keys then
        return false
    end

    for _, key in ipairs(keys) do
        self.db[key] = CopyDefaults(defaults[key] or {})
    end

    if section == "input" then
        if self.ResetInteractionRuntime then self:ResetInteractionRuntime() end
        if self.RefreshQuestScrolling then self:RefreshQuestScrolling() end
    elseif section == "automation" then
        if self.ResetAutomationRuntime then self:ResetAutomationRuntime() end
        self.runtimeAutomationPaused = false
    elseif section == "npc" or section == "quests" then
        if self.ResetAutomationRuntime then self:ResetAutomationRuntime() end
    elseif section == "rewards" then
        if self.HideVendorRewardHint then self:HideVendorRewardHint() end
        if self.RefreshVendorRewardHint then self:RefreshVendorRewardHint(true) end
    elseif section == "appearance" or section == "general" then
        if self.RefreshVisualStyle then self:RefreshVisualStyle() end
        if self.RefreshInteractionState then self:RefreshInteractionState(true) end
        if self.RefreshVendorRewardHint then self:RefreshVendorRewardHint(true) end
        if self.RefreshGossipEnhancements then self:RefreshGossipEnhancements(true) end
    end

    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
    self:Print(self:GetResetSectionLabel(section) .. " restored to defaults.", true)
    return true
end

function IF:SetEnabled(enabled, quiet)
    if not self.db then
        return
    end

    self.db.enabled = enabled and true or false

    if not self.db.enabled and self.HideVendorRewardHint then
        self:HideVendorRewardHint()
    elseif self.db.enabled and self.RefreshVendorRewardHint then
        self:RefreshVendorRewardHint(true)
    end

    if self.RefreshInteractionState then
        self:RefreshInteractionState(true)
    end
    if self.RefreshQuestScrolling then
        self:RefreshQuestScrolling()
    end

    if self.RefreshGossipEnhancements then
        self:RefreshGossipEnhancements(true)
    end

    if self.RefreshOptions then
        self:RefreshOptions()
    end

    if not quiet then
        if self.db.enabled then
            self:Print("enabled. Contextual interaction keys are available when a supported NPC interaction is open.", true)
        else
            self:Print("disabled. Interaction behavior is stopped; configuration remains available with /if.", true)
        end
    end
end

function IF:ResetSettings()
    _G.InteractionFrameDB = CopyDefaults(defaults)
    self.db = _G.InteractionFrameDB

    if self.EnsureProfileStore then
        self:EnsureProfileStore()
    end

    if self.ResetInteractionRuntime then
        self:ResetInteractionRuntime()
    end
    if self.RefreshQuestScrolling then
        self:RefreshQuestScrolling()
    end
    if self.ResetAutomationRuntime then
        self:ResetAutomationRuntime()
    end
    if self.ResetGossipEnhancementRuntime then
        self:ResetGossipEnhancementRuntime()
    end

    if self.optionsFrame and self.db.window then
        self.optionsFrame:SetWidth(self.db.window.width or 790)
        self.optionsFrame:SetHeight(self.db.window.height or 535)
    end

    if self.RefreshOptions then
        self:RefreshOptions()
    end

    self:Print("settings restored to defaults.", true)
end

function IF:ShowOptions(pageName)
    if not self.optionsFrame and self.InitializeOptions then
        self:InitializeOptions()
    end

    if self.optionsFrame then
        -- Build/select the requested page while the parent is still hidden. RefreshOptions
        -- intentionally does no work for a hidden configuration window; OnShow performs
        -- the single visible refresh after construction is complete.
        if self.SelectOptionsPage then
            self:SelectOptionsPage(pageName or "Overview")
        end
        self.optionsFrame:Show()
    end
end

function IF:PrintStatus()
    if not self.db then
        self:Print("is still initializing.", true)
        return
    end

    local state = self.db.enabled and "enabled" or "disabled"
    local inputState = self.db.input and self.db.input.enabled and "on" or "off"
    local debugState = self.db.diagnostics.debug and "on" or "off"
    local messageState = self.db.general.showStatusMessages and "on" or "off"
    local automationState = self.db.automation and self.db.automation.enabled and "on" or "off"
    local compatibilityState = self:IsVisualCompatibilityMode() and "on" or "off"
    local modifierState = self.GetAutomationModifierStatusText and self:GetAutomationModifierStatusText() or "modifier unavailable"
    self:Print("status: " .. state .. "; contextual keys: " .. inputState .. "; automation: " .. automationState .. "; visual compatibility: " .. compatibilityState .. "; debug: " .. debugState .. "; status messages: " .. messageState .. ".", true)
    self:Print("automation gate: " .. tostring(modifierState) .. ".", true)
    local profileName = self.GetActiveProfileName and self:GetActiveProfileName() or "Default"
    self:Print("profile: " .. tostring(profileName) .. " | version " .. self.version .. " | target " .. self.clientVersion .. ".", true)
end

function IF:PrintPerformanceStatus()
    local memoryText = "unavailable"
    if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage then
        UpdateAddOnMemoryUsage()
        local kb = tonumber(GetAddOnMemoryUsage(self.name) or 0) or 0
        memoryText = string.format("%.1f KB", kb)
    end

    local builtPages = 0
    if self.optionsPages then
        for _ in pairs(self.optionsPages) do builtPages = builtPages + 1 end
    end
    local optionsState = self.optionsFrame and "created" or "not created"
    local pulseActive = self.interactionPulseFrame and self.interactionPulseFrame.GetScript and self.interactionPulseFrame:GetScript("OnUpdate") and "yes" or "no"
    local focusActive = self.interactionFocusWatch and self.interactionFocusWatch.GetScript and self.interactionFocusWatch:GetScript("OnUpdate") and "yes" or "no"
    local vendorRetry = self.automationEventFrame and self.automationEventFrame.GetScript and self.automationEventFrame:GetScript("OnUpdate") and "yes" or "no"
    local recentNPCs = self.db and self.db.npcRules and type(self.db.npcRules.recent) == "table" and #self.db.npcRules.recent or 0
    local requirementCount = 0
    local requirements = self.db and self.db.questRules and self.db.questRules.requirements or nil
    if type(requirements) == "table" then for _ in pairs(requirements) do requirementCount = requirementCount + 1 end end

    self:Print("performance: memory " .. memoryText .. "; options " .. optionsState .. "; built pages " .. tostring(builtPages) .. "/10.", true)
    self:Print("runtime watchers: interaction pulse " .. pulseActive .. "; focus watch " .. focusActive .. "; vendor retry " .. vendorRetry .. ".", true)
    self:Print("stored runtime-facing data: recent NPCs " .. tostring(recentNPCs) .. "; learned quest requirements " .. tostring(requirementCount) .. "/120.", true)
end

local function ShowHelp()
    IF:Print("commands: /if (open), /if overview, /if general, /if keys, /if automation, /if npc, /if quests, /if safety, /if profiles, /if why, /if history, /if modifier, /if adapter add|remove|list, /if compatibility, /if enable, /if disable, /if toggle, /if status, /if perf, /if context, /if bindings, /if debug on|off, /if reset, /if help", true)
end

local function HandleSlashCommand(message)
    local command = string.lower(message or "")
    command = string.gsub(command, "^%s+", "")
    command = string.gsub(command, "%s+$", "")

    if command == "" or command == "open" or command == "overview" then
        IF:ShowOptions("Overview")
    elseif command == "general" or command == "recovery" then
        IF:ShowOptions("General")
    elseif command == "keybindings" or command == "keys" then
        IF:ShowOptions("Keybindings")
    elseif command == "enable" or command == "on" then
        IF:SetEnabled(true)
    elseif command == "disable" or command == "off" then
        IF:SetEnabled(false)
    elseif command == "toggle" then
        IF:SetEnabled(not IF:IsEnabled())
    elseif command == "status" then
        IF:PrintStatus()
    elseif command == "perf" or command == "performance" or command == "memory" then
        IF:PrintPerformanceStatus()
    elseif command == "automation" or command == "auto" then
        if IF.PrintAutomationStatus then
            IF:PrintAutomationStatus()
        else
            IF:Print("automation engine is not initialized yet.", true)
        end
    elseif command == "profiles" or command == "profile" or command == "transfer" then
        IF:ShowOptions("Profiles & Transfer")
    elseif command == "quests" or command == "quest" or command == "questrules" then
        IF:ShowOptions("Quest Rules")
    elseif command == "safety" then
        IF:ShowOptions("Safety")
    elseif command == "modifier" or command == "mod" then
        if IF.GetAutomationModifierStatusText then
            IF:Print(IF:GetAutomationModifierStatusText(), true)
        end
    elseif command == "adapter add" then
        if IF.AddHoveredAdapter then IF:AddHoveredAdapter() end
    elseif command == "adapter remove" then
        if IF.RemoveHoveredAdapter then IF:RemoveHoveredAdapter() end
    elseif command == "adapter list" or command == "adapters" then
        if IF.PrintCustomAdapters then IF:PrintCustomAdapters() end
    elseif command == "npc" then
        if IF.PrintCurrentNPC then
            IF:PrintCurrentNPC()
        else
            IF:Print("NPC rule engine is not initialized yet.", true)
        end
    elseif command == "why" then
        if IF.PrintAutomationWhy then
            IF:PrintAutomationWhy()
        else
            IF:Print("automation diagnostics are not initialized yet.", true)
        end
    elseif command == "history" then
        if IF.PrintAutomationHistory then
            IF:PrintAutomationHistory()
        else
            IF:Print("automation diagnostics are not initialized yet.", true)
        end
    elseif command == "context" then
        if IF.PrintInteractionContext then
            IF:PrintInteractionContext()
        else
            IF:Print("interaction engine is not initialized yet.", true)
        end
    elseif command == "bindings" then
        if IF.PrintBindings then
            IF:PrintBindings()
        else
            IF:Print("binding engine is not initialized yet.", true)
        end
    elseif command == "compatibility" or command == "compat" then
        IF:Print("visual compatibility mode: " .. (IF:IsVisualCompatibilityMode() and "on" or "off") .. ". Use /if compat on or /if compat off to change it.", true)
    elseif command == "compat on" or command == "compatibility on" then
        IF:SetVisualCompatibilityMode(true)
    elseif command == "compat off" or command == "compatibility off" then
        IF:SetVisualCompatibilityMode(false)
    elseif command == "debug on" then
        IF.db.diagnostics.debug = true
        IF:RefreshOptions()
        IF:Print("debug messages enabled.", true)
    elseif command == "debug off" then
        IF.db.diagnostics.debug = false
        IF:RefreshOptions()
        IF:Print("debug messages disabled.", true)
    elseif command == "reset" then
        -- The options UI is lazy in v1.14; initialize only the lightweight shell here so
        -- its reset confirmation dialog is registered without opening the window.
        if not IF.optionsFrame and IF.InitializeOptions then IF:InitializeOptions() end
        if StaticPopup_Show then
            StaticPopup_Show("INTERACTIONFRAME_RESET_CONFIRM")
        else
            IF:Print("open the Diagnostics & Help page to reset settings.", true)
        end
    elseif command == "help" then
        ShowHelp()
    else
        IF:Print("unknown command. Use /if help for the command list.", true)
    end
end

SLASH_INTERACTIONFRAME1 = "/interactionframe"
SLASH_INTERACTIONFRAME2 = "/if"
SlashCmdList["INTERACTIONFRAME"] = HandleSlashCommand

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(frame, event, loadedName)
    if event ~= "ADDON_LOADED" or loadedName ~= IF.name then
        return
    end

    if type(_G.InteractionFrameDB) ~= "table" then
        _G.InteractionFrameDB = CopyDefaults(defaults)
    else
        local previousSchema = tonumber(_G.InteractionFrameDB.schemaVersion or 0) or 0
        MergeMissingValues(_G.InteractionFrameDB, defaults)
        if previousSchema < 10 then
            local safety = _G.InteractionFrameDB.safety or {}
            _G.InteractionFrameDB.safety = safety
            local legacyModifier = string.upper(tostring(safety.suppressModifier or "SHIFT"))
            if legacyModifier ~= "SHIFT" and legacyModifier ~= "CTRL" and legacyModifier ~= "ALT" and legacyModifier ~= "NONE" then
                legacyModifier = "SHIFT"
            end
            if legacyModifier == "NONE" then
                safety.modifierMode = "none"
                safety.modifierKey = "SHIFT"
            else
                safety.modifierMode = "suppress"
                safety.modifierKey = legacyModifier
            end
        end
        if previousSchema < 13 then
            -- v1.13 changes only the *default for future/newly saved NPCs*. Existing
            -- per-NPC unknownPolicy values are deliberately preserved.
            if _G.InteractionFrameDB.npcRules and _G.InteractionFrameDB.npcRules.defaultUnknownPolicy == "manual" then
                _G.InteractionFrameDB.npcRules.defaultUnknownPolicy = "inherit"
            end
            local store = _G.InteractionFrameDB.profileStore
            if store and type(store.items) == "table" then
                for _, payload in pairs(store.items) do
                    if type(payload) == "table" and type(payload.npcRules) == "table"
                        and payload.npcRules.defaultUnknownPolicy == "manual" then
                        payload.npcRules.defaultUnknownPolicy = "inherit"
                    end
                end
            end
        end
        if previousSchema < 14 then
            -- Learned repeatable-quest requirements used to be unbounded. Cap both the
            -- active settings and named-profile copies during migration so an old DB
            -- cannot carry unlimited historical quest records forever.
            local function PruneRequirementMap(questRules)
                local requirements = type(questRules) == "table" and questRules.requirements or nil
                if type(requirements) ~= "table" then return end
                local count = 0
                for _ in pairs(requirements) do count = count + 1 end
                while count > 120 do
                    local oldestKey, oldestTime = nil, nil
                    for key, record in pairs(requirements) do
                        local learnedAt = type(record) == "table" and tonumber(record.learnedAt or 0) or 0
                        if oldestTime == nil or learnedAt < oldestTime then
                            oldestKey, oldestTime = key, learnedAt
                        end
                    end
                    if not oldestKey then break end
                    requirements[oldestKey] = nil
                    count = count - 1
                end
            end
            PruneRequirementMap(_G.InteractionFrameDB.questRules)
            local store = _G.InteractionFrameDB.profileStore
            if store and type(store.items) == "table" then
                for _, payload in pairs(store.items) do
                    if type(payload) == "table" then PruneRequirementMap(payload.questRules) end
                end
            end
        end
        _G.InteractionFrameDB.schemaVersion = defaults.schemaVersion
    end

    IF.db = _G.InteractionFrameDB
    IF.initialized = true

    if IF.EnsureProfileStore then
        IF:EnsureProfileStore()
    end

    if IF.InitializeInteraction then
        IF:InitializeInteraction()
    end

    if IF.InitializeAutomation then
        IF:InitializeAutomation()
    end

    if IF.InitializeGossipEnhancements then
        IF:InitializeGossipEnhancements()
    end

    -- Configuration is intentionally lazy. Building hundreds of frames/font strings at
    -- login consumed a large permanent chunk of Wrath's UI memory even when /if was
    -- never opened. ShowOptions creates the shell/pages only when the user asks for it.

    IF:Print("loaded (" .. IF.version .. "). Type /if to open configuration.", true)
    IF:Debug("saved variables initialized; internal enabled state is " .. tostring(IF.db.enabled) .. ".")

    frame:UnregisterEvent("ADDON_LOADED")
end)
