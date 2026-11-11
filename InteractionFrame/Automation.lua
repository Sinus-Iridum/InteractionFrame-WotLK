-- InteractionFrame - automation, safety, NPC Rules 2.0, and reward assistance
-- Target client: World of Warcraft 3.3.5a (Interface 30300)
-- Independently implemented from observed behavior/API patterns in legacy addons.

local IF = _G.InteractionFrame
if not IF then
    return
end

local RULE_ACTIONS = {
    acceptQuests = "Accept quests",
    turnInQuests = "Turn in completed quests",
    simpleGossip = "Select gossip/service options",
}

local RULE_ACTION_ORDER = { "acceptQuests", "turnInQuests", "simpleGossip" }
local MAX_RECENT_NPCS = 20
local MAX_SAVED_ENTRY_COUNT = 40
local MAX_LEARNED_REQUIREMENTS = 120
local UNKNOWN_POLICY_ORDER = { "inherit", "manual", "ignore" }
local UNKNOWN_POLICY_LABELS = {
    manual = "Manual",
    inherit = "Follow NPC",
    ignore = "Ignore",
}

local RULE_ACTION_STATE_LABELS = {
    inherit = "Global",
    on = "Auto",
    off = "Manual",
}

local RULE_ENTRY_STATE_LABELS = {
    inherit = "Default",
    on = "Auto",
    off = "Skip",
}

-- Fallback automation is intentionally conservative. Explicit saved NPC entries can
-- still automate any option the user deliberately marks Auto, but unsaved/global
-- fallback only treats these service types (plus ordinary one-option gossip) as safe.
local SAFE_FALLBACK_GOSSIP_TYPES = {
    gossip = true,
    vendor = true,
    trainer = true,
    taxi = true,
    banker = true,
    binder = true,
    battlemaster = true,
    auctioneer = true,
    stablemaster = true,
    petition = true,
    tabard = true,
    healer = true,
}

local GLOBAL_PRIORITY_KEYS = {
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
}

local GLOBAL_PRIORITY_LABELS = {
    completedQuest = "Completed quests",
    availableQuest = "Available quests",
    vendor = "Vendor",
    trainer = "Trainer",
    taxi = "Flight master",
    banker = "Banker",
    auctioneer = "Auctioneer",
    stablemaster = "Stable master",
    battlemaster = "Battlemaster",
    binder = "Innkeeper / hearthstone",
    healer = "Spirit healer",
    petition = "Petition",
    tabard = "Tabard",
    gossip = "Other safe gossip",
}

local QUEST_RULE_STATE_LABELS = {
    inherit = "Global",
    on = "Auto",
    off = "Manual",
}

local MAX_RECENT_QUESTS = 30
local AUTOMATION_HISTORY_LIMIT = 12

local REWARD_SPEED_ORDER = { "slow", "normal", "fast" }
local REWARD_SPEED_VALUES = { slow = 0.45, normal = 0.75, fast = 1.15 }
local REWARD_SPEED_LABELS = { slow = "Slow", normal = "Normal", fast = "Fast" }
local REWARD_INTENSITY_ORDER = { "subtle", "normal", "strong" }
local REWARD_INTENSITY_VALUES = { subtle = 0.70, normal = 1.00, strong = 1.35 }
local REWARD_INTENSITY_LABELS = { subtle = "Subtle", normal = "Normal", strong = "Strong" }

local function Bool(value)
    return value == true or value == 1
end

local function Trim(text)
    text = tostring(text or "")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    return text
end

local function NormalizeText(text)
    text = string.lower(Trim(text))
    text = string.gsub(text, "%s+", " ")
    return text
end

local function ParseLegacyNPCID(guid)
    if type(guid) ~= "string" or string.len(guid) < 12 then
        return nil
    end

    -- Original pre-6.0 GUID layout. Creature/GameObject/Vehicle IDs occupy
    -- hexadecimal characters 6..12. If a private-server client reports a
    -- different layout, InteractionFrame falls back to the NPC name.
    local typeNibble = tonumber(string.sub(guid, 5, 5), 16)
    if not typeNibble then
        return nil
    end
    local objectType = typeNibble % 8
    if objectType ~= 1 and objectType ~= 3 and objectType ~= 5 then
        return nil
    end
    return tonumber(string.sub(guid, 6, 12), 16)
end

local function MakeEntryKey(kind, subtype, name)
    return tostring(kind or "entry") .. ":" .. NormalizeText(subtype or "") .. ":" .. NormalizeText(name or "")
end

local function CopyEntryForStorage(entry)
    return {
        key = entry.key,
        name = entry.name,
        kind = entry.kind,
        subtype = entry.subtype,
        icon = entry.icon,
        state = entry.state or "inherit",
        new = entry.new and true or false,
        lastSeen = entry.lastSeen or (time and time() or 0),
    }
end

local function EntryAction(entry)
    if not entry then
        return nil
    end
    if entry.kind == "available" then
        return "acceptQuests"
    elseif entry.kind == "active" then
        return "turnInQuests"
    elseif entry.kind == "gossip" then
        return "simpleGossip"
    end
    return nil
end

local function EntryKindLabel(entry)
    if not entry then
        return "Interaction"
    end
    if entry.kind == "available" then
        return "Available quest"
    elseif entry.kind == "active" then
        return entry.isComplete and "Completed quest" or "Active quest"
    elseif entry.kind == "gossip" then
        local subtype = Trim(entry.subtype or "gossip")
        if subtype == "" then
            subtype = "gossip"
        end
        return string.upper(string.sub(subtype, 1, 1)) .. string.sub(subtype, 2)
    end
    return "Interaction"
end

local function GetEntryIcon(entry)
    if entry and entry.icon and entry.icon ~= "" then
        return entry.icon
    end
    if not entry then
        return "Interface\\GossipFrame\\GossipGossipIcon"
    end
    if entry.kind == "available" then
        return "Interface\\GossipFrame\\AvailableQuestIcon"
    elseif entry.kind == "active" then
        if entry.isComplete then
            return "Interface\\GossipFrame\\ActiveQuestIcon"
        end
        return "Interface\\GossipFrame\\IncompleteQuestIcon"
    elseif entry.kind == "gossip" then
        local subtype = tostring(entry.subtype or "gossip")
        return "Interface\\GossipFrame\\" .. subtype .. "GossipIcon"
    end
    return "Interface\\GossipFrame\\GossipGossipIcon"
end

function IF:GetNPCIdentity()
    local name, guid

    if UnitName then
        name = UnitName("npc")
    end
    if UnitGUID then
        guid = UnitGUID("npc")
    end

    local hasInteraction = self.GetContextKind and self:GetContextKind() ~= "none"
    if (not name or name == "") and hasInteraction and UnitName then
        name = UnitName("target")
        if UnitGUID then
            guid = guid or UnitGUID("target")
        end
    end

    if not name or name == "" then
        return nil
    end

    local npcID = ParseLegacyNPCID(guid)
    local key
    if npcID then
        key = "id:" .. tostring(npcID)
    else
        key = "name:" .. string.lower(tostring(name))
    end

    return {
        key = key,
        name = tostring(name),
        id = npcID,
        guid = guid,
    }
end

function IF:GetDefaultUnknownPolicy()
    local policy = self.db and self.db.npcRules and self.db.npcRules.defaultUnknownPolicy or "inherit"
    if policy ~= "manual" and policy ~= "inherit" and policy ~= "ignore" then
        policy = "inherit"
    end
    return policy
end

function IF:SetDefaultUnknownPolicy(policy)
    if not self.db or not self.db.npcRules then
        return
    end
    if policy ~= "manual" and policy ~= "inherit" and policy ~= "ignore" then
        policy = "inherit"
    end
    self.db.npcRules.defaultUnknownPolicy = policy
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:CycleDefaultUnknownPolicy()
    local current = self:GetDefaultUnknownPolicy()
    local nextValue = UNKNOWN_POLICY_ORDER[1]
    for index, value in ipairs(UNKNOWN_POLICY_ORDER) do
        if value == current then
            nextValue = UNKNOWN_POLICY_ORDER[(index % #UNKNOWN_POLICY_ORDER) + 1]
            break
        end
    end
    self:SetDefaultUnknownPolicy(nextValue)
    return nextValue
end

function IF:GetUnknownPolicyLabel(policy)
    return UNKNOWN_POLICY_LABELS[policy] or UNKNOWN_POLICY_LABELS.manual
end

function IF:EnsureNPCRuleStructure(rule, key, identity)
    if type(rule) ~= "table" then
        return nil
    end

    rule.key = rule.key or key
    rule.name = (identity and identity.name) or rule.name or key
    rule.id = (identity and identity.id) or rule.id
    if rule.enabled == nil then
        rule.enabled = true
    end

    rule.actions = type(rule.actions) == "table" and rule.actions or {}
    for action in pairs(RULE_ACTIONS) do
        local state = rule.actions[action]
        if state ~= "on" and state ~= "off" and state ~= "inherit" then
            rule.actions[action] = "inherit"
        end
    end

    if rule.unknownPolicy ~= "manual" and rule.unknownPolicy ~= "inherit" and rule.unknownPolicy ~= "ignore" then
        rule.unknownPolicy = self:GetDefaultUnknownPolicy()
    end

    if type(rule.entries) ~= "table" then
        rule.entries = { order = {}, map = {} }
    end
    rule.entries.order = type(rule.entries.order) == "table" and rule.entries.order or {}
    rule.entries.map = type(rule.entries.map) == "table" and rule.entries.map or {}

    -- Repair old or partial entry records without discarding user ordering.
    local seen = {}
    local repairedOrder = {}
    for _, entryKey in ipairs(rule.entries.order) do
        local entry = rule.entries.map[entryKey]
        if type(entry) == "table" and not seen[entryKey] then
            entry.key = entry.key or entryKey
            if entry.state ~= "on" and entry.state ~= "off" and entry.state ~= "inherit" then
                entry.state = "inherit"
            end
            seen[entryKey] = true
            table.insert(repairedOrder, entryKey)
        end
    end
    for entryKey, entry in pairs(rule.entries.map) do
        if type(entry) == "table" and not seen[entryKey] and #repairedOrder < MAX_SAVED_ENTRY_COUNT then
            entry.key = entry.key or entryKey
            if entry.state ~= "on" and entry.state ~= "off" and entry.state ~= "inherit" then
                entry.state = "inherit"
            end
            table.insert(repairedOrder, entryKey)
            seen[entryKey] = true
        end
    end
    rule.entries.order = repairedOrder
    return rule
end

local function UpdateStoredEntryFromLive(stored, live)
    stored.key = live.key
    stored.name = live.name
    stored.kind = live.kind
    stored.subtype = live.subtype
    stored.icon = live.icon
    stored.state = live.state or "inherit"
    stored.new = live.new and true or false
    stored.lastSeen = live.lastSeen or (time and time() or 0)
    return stored
end

function IF:RememberNPC(identity, liveEntries)
    if not identity or not identity.key or not self.db or not self.db.npcRules then
        return
    end

    local recent = self.db.npcRules.recent
    if type(recent) ~= "table" then
        recent = {}
        self.db.npcRules.recent = recent
    end

    local recentEntry = nil
    local recentIndex = nil
    for index = 1, #recent do
        if recent[index] and recent[index].key == identity.key then
            recentEntry = recent[index]
            recentIndex = index
            break
        end
    end

    if not recentEntry then
        recentEntry = { entries = {} }
    elseif recentIndex and recentIndex > 1 then
        table.remove(recent, recentIndex)
    elseif recentIndex == 1 then
        table.remove(recent, 1)
    end

    recentEntry.key = identity.key
    recentEntry.name = identity.name
    recentEntry.id = identity.id
    recentEntry.seen = time and time() or 0
    recentEntry.entries = type(recentEntry.entries) == "table" and recentEntry.entries or {}

    local liveCount = type(liveEntries) == "table" and #liveEntries or 0
    for index = 1, liveCount do
        local stored = recentEntry.entries[index]
        if type(stored) ~= "table" then
            stored = {}
            recentEntry.entries[index] = stored
        end
        UpdateStoredEntryFromLive(stored, liveEntries[index])
    end
    for index = #recentEntry.entries, liveCount + 1, -1 do
        recentEntry.entries[index] = nil
    end

    table.insert(recent, 1, recentEntry)
    while #recent > MAX_RECENT_NPCS do
        table.remove(recent)
    end
end

function IF:UpdateCurrentNPC(liveEntries)
    local identity = self:GetNPCIdentity()
    if not identity then
        self.currentNPC = nil
        self.currentLiveNPCEntries = nil
        return nil
    end

    self.currentNPC = identity
    if type(liveEntries) == "table" then
        self.currentLiveNPCEntries = liveEntries
    end
    self:RememberNPC(identity, liveEntries)

    if not self.selectedNPCRuleKey then
        self.selectedNPCRuleKey = identity.key
    end

    if self.RefreshOptions then
        self:RefreshOptions()
    end
    return identity
end

function IF:GetRecentNPCs()
    if not self.db or not self.db.npcRules or type(self.db.npcRules.recent) ~= "table" then
        return {}
    end
    return self.db.npcRules.recent
end

function IF:GetFilteredRecentNPCs(searchText)
    local result = {}
    local search = NormalizeText(searchText or "")
    for _, npc in ipairs(self:GetRecentNPCs()) do
        if search == "" or string.find(NormalizeText(npc.name), search, 1, true) then
            table.insert(result, npc)
        end
    end
    return result
end

function IF:GetNPCRule(key)
    if not key or not self.db or not self.db.npcRules or type(self.db.npcRules.rules) ~= "table" then
        return nil
    end
    local rule = self.db.npcRules.rules[key]
    if type(rule) == "table" then
        return self:EnsureNPCRuleStructure(rule, key)
    end
    return nil
end

function IF:GetOrCreateNPCRule(key, identity)
    if not key or not self.db or not self.db.npcRules then
        return nil
    end

    local rules = self.db.npcRules.rules
    if type(rules) ~= "table" then
        rules = {}
        self.db.npcRules.rules = rules
    end

    if type(rules[key]) ~= "table" then
        rules[key] = {
            key = key,
            name = identity and identity.name or key,
            id = identity and identity.id or nil,
            enabled = true,
            unknownPolicy = self:GetDefaultUnknownPolicy(),
            actions = {
                acceptQuests = "inherit",
                turnInQuests = "inherit",
                simpleGossip = "inherit",
            },
            entries = { order = {}, map = {} },
        }
    end

    return self:EnsureNPCRuleStructure(rules[key], key, identity)
end

function IF:GetSavedNPCRules(searchText)
    local result = {}
    if not self.db or not self.db.npcRules or type(self.db.npcRules.rules) ~= "table" then
        return result
    end
    local search = NormalizeText(searchText or "")
    for key, rawRule in pairs(self.db.npcRules.rules) do
        if type(rawRule) == "table" then
            local rule = self:EnsureNPCRuleStructure(rawRule, key)
            if search == "" or string.find(NormalizeText(rule.name), search, 1, true) then
                table.insert(result, rule)
            end
        end
    end
    table.sort(result, function(a, b)
        return NormalizeText(a.name) < NormalizeText(b.name)
    end)
    return result
end

function IF:GetSelectedNPCIdentity()
    local key = self.selectedNPCRuleKey
    if not key then
        return self.currentNPC
    end

    if self.currentNPC and self.currentNPC.key == key then
        return self.currentNPC
    end

    for _, recent in ipairs(self:GetRecentNPCs()) do
        if recent.key == key then
            return recent
        end
    end

    local rule = self:GetNPCRule(key)
    if rule then
        return { key = key, name = rule.name or key, id = rule.id }
    end
    return nil
end

function IF:GetSelectedNPCRule()
    local identity = self:GetSelectedNPCIdentity()
    if not identity then
        return nil
    end
    return self:GetNPCRule(identity.key)
end

function IF:SelectNPCRule(key)
    self.selectedNPCRuleKey = key
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:SelectCurrentNPCRule()
    local identity = self:UpdateCurrentNPC(self.currentLiveNPCEntries) or self.currentNPC
    if identity then
        self.selectedNPCRuleKey = identity.key
        if self.RefreshOptions then
            self:RefreshOptions()
        end
        return true
    end
    self:Print("no current NPC interaction is available to select.", true)
    return false
end

function IF:FindRecentNPC(key)
    for _, recent in ipairs(self:GetRecentNPCs()) do
        if recent.key == key then
            return recent
        end
    end
    return nil
end

function IF:MergeDiscoveredEntries(rule, liveEntries)
    if not rule or type(liveEntries) ~= "table" then
        return 0
    end
    self:EnsureNPCRuleStructure(rule, rule.key)

    local newCount = 0
    for _, live in ipairs(liveEntries) do
        local entryKey = live.key
        local saved = entryKey and rule.entries.map[entryKey] or nil
        if not saved and entryKey and #rule.entries.order < MAX_SAVED_ENTRY_COUNT then
            saved = CopyEntryForStorage(live)
            saved.state = "inherit"
            saved.new = true
            rule.entries.map[entryKey] = saved
            table.insert(rule.entries.order, entryKey)
            newCount = newCount + 1
        elseif saved then
            saved.name = live.name or saved.name
            saved.kind = live.kind or saved.kind
            saved.subtype = live.subtype or saved.subtype
            saved.icon = live.icon or saved.icon
            saved.lastSeen = time and time() or saved.lastSeen
        end
    end
    return newCount
end

function IF:PromoteSelectedNPCRule()
    local identity = self:GetSelectedNPCIdentity()
    if not identity then
        self:Print("select a current or recent NPC first.", true)
        return false
    end

    local rule = self:GetOrCreateNPCRule(identity.key, identity)
    if not rule then
        return false
    end

    local entries
    if self.currentNPC and self.currentNPC.key == identity.key and type(self.currentLiveNPCEntries) == "table" then
        entries = self.currentLiveNPCEntries
    else
        local recent = self:FindRecentNPC(identity.key)
        entries = recent and recent.entries or nil
    end
    local added = self:MergeDiscoveredEntries(rule, entries or {})
    self.selectedNPCRuleKey = identity.key
    self:Print("saved NPC rule for " .. tostring(rule.name) .. (added > 0 and (" with " .. tostring(added) .. " discovered interaction entries.") or "."), true)
    if self.RefreshOptions then
        self:RefreshOptions()
    end
    return true
end

function IF:GetNPCRuleEnabled(key)
    local rule = self:GetNPCRule(key)
    if not rule then
        return false
    end
    return rule.enabled ~= false
end

function IF:SetNPCRuleEnabled(key, enabled)
    local identity = self:GetSelectedNPCIdentity()
    if identity and identity.key ~= key then
        identity = nil
    end
    local rule = self:GetOrCreateNPCRule(key, identity)
    if not rule then
        return
    end
    rule.enabled = enabled and true or false
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:GetNPCRuleUnknownPolicy(key)
    local rule = self:GetNPCRule(key)
    if not rule then
        return self:GetDefaultUnknownPolicy()
    end
    return rule.unknownPolicy
end

function IF:SetNPCRuleUnknownPolicy(key, policy)
    local identity = self:GetSelectedNPCIdentity()
    if identity and identity.key ~= key then
        identity = nil
    end
    local rule = self:GetOrCreateNPCRule(key, identity)
    if not rule then
        return
    end
    if policy ~= "manual" and policy ~= "inherit" and policy ~= "ignore" then
        policy = self:GetDefaultUnknownPolicy()
    end
    rule.unknownPolicy = policy
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:CycleNPCRuleUnknownPolicy(key)
    local current = self:GetNPCRuleUnknownPolicy(key)
    local nextValue = UNKNOWN_POLICY_ORDER[1]
    for index, value in ipairs(UNKNOWN_POLICY_ORDER) do
        if value == current then
            nextValue = UNKNOWN_POLICY_ORDER[(index % #UNKNOWN_POLICY_ORDER) + 1]
            break
        end
    end
    self:SetNPCRuleUnknownPolicy(key, nextValue)
    return nextValue
end

function IF:GetNPCRuleActionState(key, action)
    local rule = self:GetNPCRule(key)
    local state = rule and rule.actions and rule.actions[action] or "inherit"
    if state ~= "on" and state ~= "off" then
        return "inherit"
    end
    return state
end

function IF:SetNPCRuleActionState(key, action, state)
    if not RULE_ACTIONS[action] then
        return
    end
    if state ~= "inherit" and state ~= "on" and state ~= "off" then
        state = "inherit"
    end

    local identity = self:GetSelectedNPCIdentity()
    if identity and identity.key ~= key then
        identity = nil
    end
    local rule = self:GetOrCreateNPCRule(key, identity)
    if not rule then
        return
    end
    rule.actions[action] = state
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:CycleNPCRuleAction(key, action)
    local current = self:GetNPCRuleActionState(key, action)
    local nextState = "inherit"
    if current == "inherit" then
        nextState = "on"
    elseif current == "on" then
        nextState = "off"
    end
    self:SetNPCRuleActionState(key, action, nextState)
    return nextState
end

function IF:SetAllNPCRuleActions(key, state)
    if not key then
        return
    end
    for action in pairs(RULE_ACTIONS) do
        self:SetNPCRuleActionState(key, action, state)
    end
end

function IF:GetOrderedNPCRuleEntries(key)
    local result = {}
    local rule = self:GetNPCRule(key)
    if not rule then
        return result
    end
    for _, entryKey in ipairs(rule.entries.order) do
        local entry = rule.entries.map[entryKey]
        if entry then
            table.insert(result, entry)
        end
    end
    return result
end

function IF:GetNPCEntryState(key, entryKey)
    local rule = self:GetNPCRule(key)
    local entry = rule and rule.entries and rule.entries.map and rule.entries.map[entryKey] or nil
    local state = entry and entry.state or "inherit"
    if state ~= "on" and state ~= "off" then
        return "inherit"
    end
    return state
end

function IF:SetNPCEntryState(key, entryKey, state)
    local rule = self:GetNPCRule(key)
    if not rule or not rule.entries or not rule.entries.map[entryKey] then
        return
    end
    if state ~= "inherit" and state ~= "on" and state ~= "off" then
        state = "inherit"
    end
    local entry = rule.entries.map[entryKey]
    entry.state = state
    entry.new = false
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:CycleNPCEntryState(key, entryKey)
    local current = self:GetNPCEntryState(key, entryKey)
    local nextState = "inherit"
    if current == "inherit" then
        nextState = "on"
    elseif current == "on" then
        nextState = "off"
    end
    self:SetNPCEntryState(key, entryKey, nextState)
    return nextState
end

function IF:MoveNPCRuleEntry(key, entryKey, offset)
    local rule = self:GetNPCRule(key)
    if not rule or not rule.entries then
        return false
    end
    local order = rule.entries.order
    local currentIndex
    for index, value in ipairs(order) do
        if value == entryKey then
            currentIndex = index
            break
        end
    end
    if not currentIndex then
        return false
    end
    local newIndex = currentIndex + (tonumber(offset) or 0)
    if newIndex < 1 or newIndex > #order then
        return false
    end
    order[currentIndex], order[newIndex] = order[newIndex], order[currentIndex]
    if self.RefreshOptions then
        self:RefreshOptions()
    end
    return true
end

function IF:MarkNPCRuleEntriesReviewed(key)
    local rule = self:GetNPCRule(key)
    if not rule then
        return
    end
    for _, entry in pairs(rule.entries.map) do
        if type(entry) == "table" and entry.new then
            if rule.unknownPolicy == "ignore" and entry.state == "inherit" then
                entry.state = "off"
            end
            entry.new = false
        end
    end
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:ResetNPCRuleEntries(key)
    local rule = self:GetNPCRule(key)
    if not rule then
        return
    end
    for _, entry in pairs(rule.entries.map) do
        if type(entry) == "table" then
            entry.state = "inherit"
            entry.new = false
        end
    end
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:GetNPCRuleNewEntryCount(key)
    local count = 0
    local rule = self:GetNPCRule(key)
    if not rule then
        return count
    end
    for _, entry in pairs(rule.entries.map) do
        if type(entry) == "table" and entry.new then
            count = count + 1
        end
    end
    return count
end

function IF:DeleteNPCRule(key)
    if not key or not self.db or not self.db.npcRules or type(self.db.npcRules.rules) ~= "table" then
        return
    end
    self.db.npcRules.rules[key] = nil
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:GetRuleActionLabel(action)
    return RULE_ACTIONS[action] or tostring(action)
end

function IF:GetNPCRuleActionStateLabel(state)
    return RULE_ACTION_STATE_LABELS[state] or RULE_ACTION_STATE_LABELS.inherit
end

function IF:GetNPCEntryStateLabel(state)
    return RULE_ENTRY_STATE_LABELS[state] or RULE_ENTRY_STATE_LABELS.inherit
end

function IF:GetRuleActionOrder()
    return RULE_ACTION_ORDER
end

function IF:GetEntryKindLabel(entry)
    return EntryKindLabel(entry)
end

function IF:GetEntryIcon(entry)
    return GetEntryIcon(entry)
end

-- Configuration-only resolver used by NPC Rules 3.0. Unlike ResolveAutomationEntry,
-- this deliberately ignores the *current physical modifier key state* so the editor can
-- explain the saved behavior of any selected NPC, including one that is not currently open.
function IF:GetNPCRuleConfiguredActionResult(rule, action)
    local state = rule and rule.actions and rule.actions[action] or "inherit"
    if state == "on" then
        return "auto", "Auto", "NPC rule"
    elseif state == "off" then
        return "manual", "Manual", "NPC rule"
    end
    local enabled = self.db and self.db.automation and self.db.automation[action] and true or false
    return enabled and "auto" or "manual", enabled and "Global -> Auto" or "Global -> Manual", "global setting"
end

function IF:GetNPCEntryConfiguredResult(identity, rule, entry)
    if not rule or not entry then
        return "manual", "Manual", "No saved rule", { "No saved NPC rule is available." }
    end

    local steps = {}
    if rule.enabled == false then
        return "manual", "Rule paused", "NPC rule", { "This NPC rule is paused." }
    end
    if self:IsNPCExcluded(identity) then
        return "blocked", "Never Automate", "NPC safety exclusion", { "This NPC is on the Never Automate safety list." }
    end

    if entry.state == "on" then
        return "auto", "Auto", "specific NPC entry", { "This interaction is explicitly set to Auto." }
    elseif entry.state == "off" then
        return "skip", "Skip", "specific NPC entry", { "This interaction is explicitly set to Skip." }
    end

    table.insert(steps, "Entry choice: Follow NPC.")
    if entry.new then
        local policy = rule.unknownPolicy or self:GetDefaultUnknownPolicy()
        if policy == "manual" then
            table.insert(steps, "The interaction is NEW and this NPC keeps new choices Manual.")
            return "manual", "NEW -> Manual", "new-option policy", steps
        elseif policy == "ignore" then
            table.insert(steps, "The interaction is NEW and this NPC ignores new choices.")
            return "skip", "NEW -> Ignore", "new-option policy", steps
        else
            table.insert(steps, "The interaction is NEW and follows this NPC's behavior.")
        end
    end

    local action = EntryAction(entry)
    if not action then
        table.insert(steps, "This interaction type is unsupported for automation.")
        return "blocked", "Unsupported", "safety", steps
    end

    if entry.kind == "available" or entry.kind == "active" then
        local qrule = self:GetQuestRule(entry.name)
        if qrule and qrule.excluded then
            table.insert(steps, "The quest is marked Never Automate in Quest Rules.")
            return "blocked", "Quest blocked", "Quest Rule safety", steps
        end
        if qrule then
            local state = qrule[action]
            if state == "on" then
                table.insert(steps, "Quest Rules explicitly set this quest to Auto.")
                return "auto", "Quest Rule -> Auto", "Quest Rule", steps
            elseif state == "off" then
                table.insert(steps, "Quest Rules explicitly keep this quest Manual.")
                return "manual", "Quest Rule -> Manual", "Quest Rule", steps
            end
        end
        local requirementsOK, requirementReason = self:HasKnownQuestRequirements(entry.name)
        if not requirementsOK then
            table.insert(steps, "Known repeatable requirement is not satisfied: " .. tostring(requirementReason) .. ".")
            return "blocked", "Requirements missing", "repeatable quest requirements", steps
        end
        local metadata = self.GetQuestMetadata and self:GetQuestMetadata(entry.name) or nil
        if entry.kind == "available" and metadata and metadata.isTrivial == true
            and not (self.db and self.db.automation and self.db.automation.acceptTrivialQuests) then
            table.insert(steps, "Trivial quest auto-accept is Off.")
            return "manual", "Trivial -> Manual", "trivial quest safety", steps
        end
    end

    local result, label, source = self:GetNPCRuleConfiguredActionResult(rule, action)
    if source == "NPC rule" then
        table.insert(steps, "NPC behavior for " .. tostring(RULE_ACTIONS[action] or action) .. " is " .. (result == "auto" and "Auto." or "Manual."))
    else
        table.insert(steps, "NPC behavior follows the global setting for " .. tostring(RULE_ACTIONS[action] or action) .. ".")
        table.insert(steps, "Global result: " .. (result == "auto" and "Auto." or "Manual."))
    end
    return result, label, source, steps
end

function IF:GetNPCRuleBehaviorSummary(identity, rule)
    if not identity then
        return { headline = "No NPC selected", tone = "manual", first = nil, firstEntry = nil, why = { "Select an NPC to inspect its behavior." } }
    end
    if not rule then
        return { headline = "Not saved yet", tone = "manual", first = nil, firstEntry = nil, why = { "Save this NPC before InteractionFrame can keep per-NPC behavior." } }
    end
    if not self:IsEnabled() then
        return { headline = "InteractionFrame is disabled", tone = "blocked", first = nil, firstEntry = nil, why = { "The addon's internal master switch is Off." } }
    end
    if not self.db or not self.db.automation or not self.db.automation.enabled then
        return { headline = "Automation is Off", tone = "manual", first = nil, firstEntry = nil, why = { "Automation is disabled on the Automation page." } }
    end
    if self.IsInteractionAutomationPaused and self:IsInteractionAutomationPaused() then
        return { headline = "Automation is temporarily paused", tone = "manual", first = nil, firstEntry = nil, why = { "Automation is paused from the gossip utility dock." } }
    end
    if self:IsAutomationSuppressed() then
        return { headline = self:GetAutomationModifierKey() .. " is suppressing automation", tone = "manual", first = nil, firstEntry = nil, why = { "Hold-to-Suppress is active and the modifier is held right now." } }
    end
    if self:IsAutomationActivationMissing() then
        return { headline = "Hold " .. self:GetAutomationModifierKey() .. " to activate", tone = "manual", first = nil, firstEntry = nil, why = { "Hold-to-Activate is enabled and the required modifier is not currently held." } }
    end
    if rule.enabled == false then
        return { headline = "Rule paused", tone = "manual", first = nil, firstEntry = nil, why = { "This NPC rule is currently paused." } }
    end
    if self:IsNPCExcluded(identity) then
        return { headline = "Automation blocked by Safety", tone = "blocked", first = nil, firstEntry = nil, why = { "This NPC is on the Never Automate safety list." } }
    end

    local ordered = self:GetOrderedNPCRuleEntries(identity.key)
    local firstBlocked = nil
    for _, entry in ipairs(ordered or {}) do
        local result, label, source, steps = self:GetNPCEntryConfiguredResult(identity, rule, entry)
        if result == "auto" then
            local why = { "Priority chooses the first eligible automatic interaction." }
            for _, step in ipairs(steps or {}) do table.insert(why, step) end
            table.insert(why, "Result: Auto " .. tostring(entry.name or "interaction") .. ".")
            return { headline = "Will choose " .. tostring(entry.name or "interaction"), tone = "auto", first = label, firstEntry = entry, source = source, why = why }
        elseif not firstBlocked then
            firstBlocked = { entry = entry, result = result, label = label, source = source, steps = steps }
        end
    end

    if firstBlocked and firstBlocked.entry then
        local why = { "The highest-priority matching interaction is " .. tostring(firstBlocked.entry.name or "an interaction") .. "." }
        for _, step in ipairs(firstBlocked.steps or {}) do table.insert(why, step) end
        table.insert(why, "Result: " .. tostring(firstBlocked.label or "Manual") .. ".")
        return { headline = tostring(firstBlocked.entry.name or "Interaction") .. " is " .. tostring(firstBlocked.label or "Manual"), tone = firstBlocked.result or "manual", first = firstBlocked.label, firstEntry = firstBlocked.entry, source = firstBlocked.source, why = why }
    end

    return { headline = "No saved priority choice", tone = "manual", first = nil, firstEntry = nil, why = { "No saved interaction in this rule is currently eligible for automatic selection." } }
end

local function QuestRuleKey(title)
    return NormalizeText(title or "")
end

function IF:EnsureQuestRules()
    if not self.db then return nil end
    if type(self.db.questRules) ~= "table" then self.db.questRules = {} end
    local root = self.db.questRules
    if type(root.rules) ~= "table" then root.rules = {} end
    if type(root.recent) ~= "table" then root.recent = {} end
    if type(root.requirements) ~= "table" then root.requirements = {} end
    return root
end

function IF:RememberQuest(title, metadata)
    title = Trim(title or "")
    if title == "" then return nil end
    local root = self:EnsureQuestRules()
    if not root then return nil end
    local key = QuestRuleKey(title)

    local previous = root.rules[key]
    for _, oldRecord in ipairs(root.recent) do
        if oldRecord and oldRecord.key == key then
            previous = previous or oldRecord
            break
        end
    end

    local function ResolveFlag(field)
        if metadata and metadata[field] ~= nil then return Bool(metadata[field]) end
        return previous and previous[field] and true or false
    end

    local record = {
        key = key,
        title = title,
        lastSeen = time and time() or 0,
        isTrivial = ResolveFlag("isTrivial"),
        isDaily = ResolveFlag("isDaily"),
        isRepeatable = ResolveFlag("isRepeatable"),
    }
    for index = #root.recent, 1, -1 do
        if root.recent[index] and root.recent[index].key == key then
            table.remove(root.recent, index)
        end
    end
    table.insert(root.recent, 1, record)
    while #root.recent > MAX_RECENT_QUESTS do table.remove(root.recent) end

    if root.rules[key] then
        local rule = root.rules[key]
        rule.title = title
        rule.lastSeen = record.lastSeen
        if metadata and metadata.isTrivial ~= nil then rule.isTrivial = Bool(metadata.isTrivial) elseif rule.isTrivial == nil then rule.isTrivial = record.isTrivial end
        if metadata and metadata.isDaily ~= nil then rule.isDaily = Bool(metadata.isDaily) elseif rule.isDaily == nil then rule.isDaily = record.isDaily end
        if metadata and metadata.isRepeatable ~= nil then rule.isRepeatable = Bool(metadata.isRepeatable) elseif rule.isRepeatable == nil then rule.isRepeatable = record.isRepeatable end
    end
    return record
end

function IF:GetQuestMetadata(title)
    local root = self:EnsureQuestRules()
    if not root then return nil end
    local key = QuestRuleKey(title)
    local rule = root.rules[key]
    if rule then return rule end
    for _, record in ipairs(root.recent) do
        if record.key == key then return record end
    end
    return nil
end

function IF:GetQuestRule(title)
    local root = self:EnsureQuestRules()
    if not root then return nil end
    return root.rules[QuestRuleKey(title)]
end

function IF:GetOrCreateQuestRule(title)
    title = Trim(title or "")
    if title == "" then return nil end
    local root = self:EnsureQuestRules()
    local key = QuestRuleKey(title)
    if not root.rules[key] then
        local existing = nil
        for _, record in ipairs(root.recent) do
            if record and record.key == key then existing = record break end
        end
        root.rules[key] = {
            key = key,
            title = title,
            acceptQuests = "inherit",
            turnInQuests = "inherit",
            excluded = false,
            lastSeen = time and time() or 0,
            isTrivial = existing and existing.isTrivial and true or false,
            isDaily = existing and existing.isDaily and true or false,
            isRepeatable = existing and existing.isRepeatable and true or false,
        }
    end
    self:RememberQuest(title, root.rules[key])
    return root.rules[key]
end

function IF:DeleteQuestRule(title)
    local root = self:EnsureQuestRules()
    if not root then return false end
    local key = QuestRuleKey(title)
    if not root.rules[key] then return false end
    root.rules[key] = nil
    if self.selectedQuestRuleKey == key then self.selectedQuestRuleKey = nil end
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
    return true
end

function IF:GetQuestRuleState(title, action)
    local rule = self:GetQuestRule(title)
    if not rule then return "inherit" end
    local state = rule[action]
    if state ~= "on" and state ~= "off" then state = "inherit" end
    return state
end

function IF:GetQuestRuleStateLabel(state)
    return QUEST_RULE_STATE_LABELS[state] or QUEST_RULE_STATE_LABELS.inherit
end

function IF:SetQuestRuleState(title, action, state)
    if action ~= "acceptQuests" and action ~= "turnInQuests" then return false end
    if state ~= "on" and state ~= "off" and state ~= "inherit" then state = "inherit" end
    local rule = self:GetOrCreateQuestRule(title)
    if not rule then return false end
    rule[action] = state
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
    return true
end

function IF:SetQuestRuleExcluded(title, excluded)
    local rule = self:GetOrCreateQuestRule(title)
    if not rule then return false end
    rule.excluded = excluded and true or false
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
    return true
end

function IF:GetSavedQuestRules(searchText)
    local root = self:EnsureQuestRules()
    local result = {}
    local search = NormalizeText(searchText or "")
    for key, rule in pairs(root and root.rules or {}) do
        if search == "" or string.find(NormalizeText(rule.title or key), search, 1, true) then
            table.insert(result, rule)
        end
    end
    table.sort(result, function(a, b) return tostring(a.title or "") < tostring(b.title or "") end)
    return result
end

function IF:GetRecentQuestRules(searchText)
    local root = self:EnsureQuestRules()
    local result = {}
    local search = NormalizeText(searchText or "")
    for _, record in ipairs(root and root.recent or {}) do
        if search == "" or string.find(NormalizeText(record.title or ""), search, 1, true) then
            table.insert(result, record)
        end
    end
    return result
end

function IF:SelectQuestRule(keyOrTitle)
    local root = self:EnsureQuestRules()
    if not root then return end
    local key = root.rules[keyOrTitle] and keyOrTitle or QuestRuleKey(keyOrTitle)
    self.selectedQuestRuleKey = key
    if self.RefreshOptions then self:RefreshOptions() end
end

function IF:GetSelectedQuestIdentity()
    local root = self:EnsureQuestRules()
    local key = self.selectedQuestRuleKey
    if not root or not key then return nil end
    local rule = root.rules[key]
    if rule then return { key = key, title = rule.title } end
    for _, record in ipairs(root.recent) do
        if record.key == key then return { key = key, title = record.title } end
    end
    return nil
end

function IF:SelectCurrentQuestRule()
    local title = self.currentQuestTitle
    if (not title or title == "") and GetTitleText then title = GetTitleText() end
    if title and title ~= "" then
        self:RememberQuest(title)
        self:SelectQuestRule(title)
        return true
    end
    return false
end

function IF:PruneQuestRequirements(root)
    root = root or self:EnsureQuestRules()
    if not root or type(root.requirements) ~= "table" then return end
    local count = 0
    for _ in pairs(root.requirements) do count = count + 1 end
    while count > MAX_LEARNED_REQUIREMENTS do
        local oldestKey, oldestTime = nil, nil
        for key, record in pairs(root.requirements) do
            local learnedAt = type(record) == "table" and tonumber(record.learnedAt or 0) or 0
            if oldestTime == nil or learnedAt < oldestTime then
                oldestKey, oldestTime = key, learnedAt
            end
        end
        if not oldestKey then break end
        root.requirements[oldestKey] = nil
        count = count - 1
    end
end

function IF:CaptureQuestRequirements(title)
    title = Trim(title or "")
    if title == "" then return false, "quest title unavailable" end
    local root = self:EnsureQuestRules()
    local requirements = { items = {}, money = 0, learnedAt = time and time() or 0 }
    local count = GetNumQuestItems and (tonumber(GetNumQuestItems() or 0) or 0) or 0
    for index = 1, count do
        local link = GetQuestItemLink and GetQuestItemLink("required", index) or nil
        local quantity = 1
        if GetQuestItemInfo then
            local _, _, requiredCount = GetQuestItemInfo("required", index)
            quantity = tonumber(requiredCount or 1) or 1
        end
        if not link then return false, "required item data is still loading" end
        local id = string.match(link, "item:(%d+)")
        if id then
            table.insert(requirements.items, { id = tonumber(id) or id, count = tonumber(quantity or 1) or 1 })
        end
    end
    local money = GetQuestMoneyToGet and (tonumber(GetQuestMoneyToGet() or 0) or 0) or 0
    if money > 0 then requirements.money = money end
    root.requirements[QuestRuleKey(title)] = requirements
    self:PruneQuestRequirements(root)
    return true, requirements
end

function IF:HasKnownQuestRequirements(title)
    local root = self:EnsureQuestRules()
    local req = root and root.requirements and root.requirements[QuestRuleKey(title)] or nil
    if not req then return true, "no learned requirements" end
    for _, item in ipairs(req.items or {}) do
        local count = GetItemCount and (tonumber(GetItemCount(item.id) or 0) or 0) or 0
        if count < (tonumber(item.count) or 1) then
            return false, "missing required item(s)"
        end
    end
    local money = tonumber(req.money or 0) or 0
    if money > 0 then
        local owned = GetMoney and (tonumber(GetMoney() or 0) or 0) or 0
        if owned < money then return false, "not enough money for the quest requirement" end
    end
    return true, "requirements satisfied"
end

function IF:GetExcludedNPCs()
    if not self.db or not self.db.safety then return {} end
    if type(self.db.safety.excludedNPCs) ~= "table" then self.db.safety.excludedNPCs = {} end
    return self.db.safety.excludedNPCs
end

function IF:IsNPCExcluded(identity)
    identity = identity or self.currentNPC
    if not identity or not identity.key then return false end
    return self:GetExcludedNPCs()[identity.key] ~= nil
end

function IF:SetNPCExcluded(identity, excluded)
    identity = identity or self.currentNPC
    if not identity or not identity.key then return false end
    local list = self:GetExcludedNPCs()
    if excluded then
        list[identity.key] = { key = identity.key, name = identity.name, id = identity.id }
    else
        list[identity.key] = nil
    end
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
    return true
end

function IF:GetGlobalPriorityLabel(key)
    return GLOBAL_PRIORITY_LABELS[key] or tostring(key or "Interaction")
end

function IF:GetGlobalPriority()
    if not self.db or not self.db.automation then return GLOBAL_PRIORITY_KEYS end
    local source = self.db.automation.globalPriority
    if type(source) ~= "table" then source = {} end
    local valid, result = {}, {}
    for _, key in ipairs(GLOBAL_PRIORITY_KEYS) do valid[key] = true end
    for _, key in ipairs(source) do
        if valid[key] then table.insert(result, key); valid[key] = nil end
    end
    for _, key in ipairs(GLOBAL_PRIORITY_KEYS) do
        if valid[key] then table.insert(result, key) end
    end
    self.db.automation.globalPriority = result
    return result
end

function IF:MoveGlobalPriority(key, offset)
    local priority = self:GetGlobalPriority()
    local current
    for index, value in ipairs(priority) do if value == key then current = index break end end
    if not current then return false end
    local target = math.max(1, math.min(#priority, current + (tonumber(offset) or 0)))
    if target == current then return false end
    table.remove(priority, current)
    table.insert(priority, target, key)
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
    return true
end

function IF:GetEffectiveAutomationSetting(action)
    if not self.db or not self.db.automation then
        return false, "unavailable"
    end

    local identity = self.currentNPC
    if identity then
        local rule = self:GetNPCRule(identity.key)
        if rule and rule.enabled ~= false then
            local state = rule.actions and rule.actions[action] or "inherit"
            if state == "on" then
                return true, "NPC rule"
            elseif state == "off" then
                return false, "NPC rule"
            end
        end
    end

    return self.db.automation[action] and true or false, "global setting"
end

function IF:GetAutomationModifierMode()
    if not self.db or not self.db.safety then return "suppress" end
    local mode = tostring(self.db.safety.modifierMode or "suppress")
    if mode ~= "none" and mode ~= "suppress" and mode ~= "activate" then mode = "suppress" end
    return mode
end

function IF:SetAutomationModifierMode(mode)
    if not self.db or not self.db.safety then return end
    mode = string.lower(tostring(mode or "none"))
    if mode ~= "none" and mode ~= "suppress" and mode ~= "activate" then mode = "none" end
    self.db.safety.modifierMode = mode
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
end

function IF:CycleAutomationModifierMode()
    local order = { "none", "suppress", "activate" }
    local current = self:GetAutomationModifierMode()
    local nextValue = order[1]
    for index, value in ipairs(order) do
        if value == current then nextValue = order[(index % #order) + 1] break end
    end
    self:SetAutomationModifierMode(nextValue)
    return nextValue
end

function IF:GetAutomationModifierModeLabel(mode)
    mode = mode or self:GetAutomationModifierMode()
    if mode == "suppress" then return "Hold to Suppress" end
    if mode == "activate" then return "Hold to Activate" end
    return "No Modifier"
end

function IF:GetAutomationModifierKey()
    if not self.db or not self.db.safety then return "SHIFT" end
    local key = tostring(self.db.safety.modifierKey or self.db.safety.suppressModifier or "SHIFT")
    key = string.upper(key)
    if key ~= "SHIFT" and key ~= "CTRL" and key ~= "ALT" then key = "SHIFT" end
    return key
end

function IF:SetAutomationModifierKey(modifier)
    if not self.db or not self.db.safety then return end
    modifier = string.upper(tostring(modifier or "SHIFT"))
    if modifier ~= "SHIFT" and modifier ~= "CTRL" and modifier ~= "ALT" then modifier = "SHIFT" end
    self.db.safety.modifierKey = modifier
    self.db.safety.suppressModifier = modifier
    if self.SaveActiveProfile then self:SaveActiveProfile() end
    if self.RefreshOptions then self:RefreshOptions() end
end

function IF:CycleAutomationModifierKey()
    local current = self:GetAutomationModifierKey()
    local order = { "SHIFT", "CTRL", "ALT" }
    local nextValue = order[1]
    for index, value in ipairs(order) do
        if value == current then nextValue = order[(index % #order) + 1] break end
    end
    self:SetAutomationModifierKey(nextValue)
    return nextValue
end

function IF:IsAutomationModifierHeld()
    local modifier = self:GetAutomationModifierKey()
    if modifier == "SHIFT" then return IsShiftKeyDown and IsShiftKeyDown() or false end
    if modifier == "CTRL" then return IsControlKeyDown and IsControlKeyDown() or false end
    if modifier == "ALT" then return IsAltKeyDown and IsAltKeyDown() or false end
    return false
end

function IF:IsAutomationSuppressed()
    return self:GetAutomationModifierMode() == "suppress" and self:IsAutomationModifierHeld()
end

function IF:IsAutomationActivationMissing()
    return self:GetAutomationModifierMode() == "activate" and not self:IsAutomationModifierHeld()
end

function IF:GetAutomationModifierStatusText()
    local mode = self:GetAutomationModifierMode()
    if mode == "none" then return "No modifier requirement" end
    local key = self:GetAutomationModifierKey()
    if mode == "suppress" then
        return "Hold " .. key .. " to suppress" .. (self:IsAutomationModifierHeld() and " (held now)" or "")
    end
    return "Hold " .. key .. " to activate" .. (self:IsAutomationModifierHeld() and " (active now)" or " (not held)")
end

-- Compatibility wrappers for v1.10 code and imported profiles.
function IF:GetSuppressionModifier() return self:GetAutomationModifierKey() end
function IF:SetSuppressionModifier(modifier) return self:SetAutomationModifierKey(modifier) end
function IF:CycleSuppressionModifier() return self:CycleAutomationModifierKey() end

local function AutomationOutcomeLabel(outcome)
    if outcome == "acted" then
        return "ACTED"
    elseif outcome == "preview" then
        return "DRY RUN"
    elseif outcome == "blocked" then
        return "BLOCKED"
    elseif outcome == "manual" then
        return "MANUAL"
    elseif outcome == "error" then
        return "ERROR"
    end
    return "INFO"
end

local function AutomationClockText()
    if date then
        return date("%H:%M:%S")
    end
    local seconds = GetTime and math.floor(GetTime() or 0) or 0
    local minutes = math.floor(seconds / 60) % 60
    local hours = math.floor(seconds / 3600) % 24
    return string.format("%02d:%02d:%02d", hours, minutes, seconds % 60)
end

function IF:ShowAutomationActionFeedback(text, outcome)
    if not self.db or not self.db.automation or not self.db.automation.showActionFeedback then
        return
    end
    if outcome ~= "acted" and outcome ~= "preview" then
        return
    end

    local message = tostring(text or "")
    if message == "" then
        return
    end
    if outcome == "preview" then
        message = "Dry run: " .. message
    end

    local r, g, b = 1.0, 0.82, 0.0
    if self.GetAppearanceColor then
        r, g, b = self:GetAppearanceColor("labelColor")
    end
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        UIErrorsFrame:AddMessage("InteractionFrame: " .. message, r or 1, g or 0.82, b or 0, 1.0, 1)
    end
end

function IF:RecordAutomationDecision(text, outcome, source, action, target)
    text = tostring(text or "")
    outcome = tostring(outcome or "info")
    local now = GetTime and GetTime() or 0
    self.automationHistory = self.automationHistory or {}

    local previous = self.automationHistory[1]
    local duplicate = previous and previous.text == text and previous.outcome == outcome
        and previous.time and (now - previous.time) < 0.30
    if duplicate then
        self.lastAutomationRecord = previous
        self.lastAutomationDecision = text
        return
    end

    local record = {
        text = text,
        outcome = outcome,
        source = source and tostring(source) or nil,
        action = action and tostring(action) or nil,
        target = target and tostring(target) or nil,
        npc = self.currentNPC and tostring(self.currentNPC.name or "") or nil,
        clock = AutomationClockText(),
        time = now,
    }

    self.lastAutomationRecord = record
    self.lastAutomationDecision = text
    table.insert(self.automationHistory, 1, record)
    while #self.automationHistory > AUTOMATION_HISTORY_LIMIT do
        table.remove(self.automationHistory)
    end

    self:Debug("automation [" .. AutomationOutcomeLabel(outcome) .. "]: " .. text)
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:GetAutomationHistory()
    return self.automationHistory or {}
end

function IF:ClearAutomationHistory()
    self.automationHistory = {}
    self.lastAutomationRecord = nil
    self.lastAutomationDecision = nil
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:FormatAutomationHistoryRecord(record)
    if type(record) ~= "table" then
        return tostring(record or "")
    end
    local prefix = "[" .. tostring(record.clock or "--:--:--") .. "] " .. AutomationOutcomeLabel(record.outcome)
    local source = record.source and record.source ~= "" and (" | " .. record.source) or ""
    return prefix .. source .. " | " .. tostring(record.text or "")
end

function IF:PrintAutomationWhy()
    local record = self.lastAutomationRecord
    if not record then
        self:Print("no automation decision has been recorded yet.", true)
        return
    end
    self:Print("last automation decision: " .. AutomationOutcomeLabel(record.outcome) .. " - " .. tostring(record.text or ""), true)
    if record.source then
        self:Print("  source: " .. tostring(record.source), true)
    end
    if record.action then
        self:Print("  action: " .. tostring(self:GetRuleActionLabel(record.action) or record.action), true)
    end
    if record.target then
        self:Print("  target: " .. tostring(record.target), true)
    end
    if record.npc and record.npc ~= "" then
        self:Print("  NPC: " .. tostring(record.npc), true)
    end
end

function IF:PrintAutomationHistory()
    local history = self:GetAutomationHistory()
    if #history == 0 then
        self:Print("automation decision history is empty.", true)
        return
    end
    self:Print("recent automation decisions:", true)
    for index = 1, math.min(#history, 8) do
        self:Print("  " .. tostring(index) .. ". " .. self:FormatAutomationHistoryRecord(history[index]), true)
    end
end

function IF:CanAutomationMasterRun()
    if not self:IsEnabled() then
        return false, "addon disabled"
    end
    if not self.db or not self.db.automation or not self.db.automation.enabled then
        return false, "automation disabled"
    end
    if self.IsInteractionAutomationPaused and self:IsInteractionAutomationPaused() then
        return false, "paused from gossip toolbar"
    end
    if self:IsAutomationSuppressed() then
        return false, self:GetAutomationModifierKey() .. " held (suppression mode)"
    end
    if self:IsAutomationActivationMissing() then
        return false, "hold " .. self:GetAutomationModifierKey() .. " to activate automation"
    end
    return true, "automation enabled"
end

function IF:CanAutomate(action)
    local master, reason = self:CanAutomationMasterRun()
    if not master then
        return false, reason
    end

    local enabled, source = self:GetEffectiveAutomationSetting(action)
    if not enabled then
        return false, action .. " disabled by " .. source
    end
    return true, source
end

function IF:PerformAutomationAction(signature, description, callback, source, action, target, callbackArg)
    local now = GetTime and GetTime() or 0
    if self.lastAutomationSignature == signature and self.lastAutomationTime and (now - self.lastAutomationTime) < 0.20 then
        return false
    end

    self.lastAutomationSignature = signature
    self.lastAutomationTime = now

    if self.db and self.db.automation and self.db.automation.dryRun then
        self:RecordAutomationDecision(description, "preview", source or "dry run", action, target)
        self:ShowAutomationActionFeedback(description, "preview")
        return true
    end

    local success, ok
    if callback then
        if callbackArg ~= nil then
            success, ok = pcall(callback, callbackArg)
        else
            success, ok = pcall(callback)
        end
    else
        success, ok = true, false
    end
    if not success then
        self:RecordAutomationDecision("Automation action failed: " .. tostring(ok), "error", source, action, target)
        return false
    end
    if ok == false then
        self:RecordAutomationDecision("Automation target was no longer available: " .. tostring(description), "blocked", source, action, target)
        return false
    end

    self:RecordAutomationDecision(description, "acted", source, action, target)
    self:ShowAutomationActionFeedback(description, "acted")
    return true
end

local function ClearLiveEntries(entries)
    for index = #entries, 1, -1 do entries[index] = nil end
    return entries
end

local function BeginLiveEntries()
    IF.liveEntriesScratch = IF.liveEntriesScratch or {}
    return ClearLiveEntries(IF.liveEntriesScratch)
end

local function AcquireLiveEntry(entries)
    IF.liveEntryPool = IF.liveEntryPool or {}
    local index = #entries + 1
    local entry = IF.liveEntryPool[index]
    if not entry then
        entry = {}
        IF.liveEntryPool[index] = entry
    end
    -- Clear optional fields that may have belonged to a different interaction type.
    entry.key = nil
    entry.name = nil
    entry.kind = nil
    entry.subtype = nil
    entry.icon = nil
    entry.index = nil
    entry.source = nil
    entry.isTrivial = nil
    entry.isDaily = nil
    entry.isRepeatable = nil
    entry.isComplete = nil
    entry.select = nil
    entries[index] = entry
    return entry
end

local function SelectLiveEntry(entry)
    if not entry then return false end
    local index = tonumber(entry.index)
    if not index then return false end
    if entry.source == "gossip" then
        if entry.kind == "available" and SelectGossipAvailableQuest then
            SelectGossipAvailableQuest(index); return true
        elseif entry.kind == "active" and SelectGossipActiveQuest then
            SelectGossipActiveQuest(index); return true
        elseif entry.kind == "gossip" and SelectGossipOption then
            SelectGossipOption(index); return true
        end
    elseif entry.source == "quest-greeting" then
        if entry.kind == "available" and SelectAvailableQuest then
            SelectAvailableQuest(index); return true
        elseif entry.kind == "active" and SelectActiveQuest then
            SelectActiveQuest(index); return true
        end
    end
    return false
end

local function BuildGossipEntries()
    local entries = BeginLiveEntries()

    local availableCount = GetNumGossipAvailableQuests and (tonumber(GetNumGossipAvailableQuests() or 0) or 0) or 0
    local availableValues = GetGossipAvailableQuests and { GetGossipAvailableQuests() } or {}
    for index = 1, availableCount do
        local offset = (index - 1) * 5
        local title = availableValues[offset + 1]
        local isTrivial = availableValues[offset + 3]
        local isDaily = availableValues[offset + 4]
        local isRepeatable = availableValues[offset + 5]
        if title and title ~= "" then
            local icon = "Interface\\GossipFrame\\AvailableQuestIcon"
            if Bool(isDaily) then
                icon = "Interface\\GossipFrame\\DailyQuestIcon"
            elseif Bool(isRepeatable) then
                icon = "Interface\\GossipFrame\\DailyActiveQuestIcon"
            end
            local entry = AcquireLiveEntry(entries)
            entry.key = MakeEntryKey("available", "", title)
            entry.name = tostring(title)
            entry.kind = "available"
            entry.subtype = ""
            entry.icon = icon
            entry.index = index
            entry.source = "gossip"
            entry.isTrivial = Bool(isTrivial)
            entry.isDaily = Bool(isDaily)
            entry.isRepeatable = Bool(isRepeatable)
        end
    end

    local activeCount = GetNumGossipActiveQuests and (tonumber(GetNumGossipActiveQuests() or 0) or 0) or 0
    local activeValues = GetGossipActiveQuests and { GetGossipActiveQuests() } or {}
    for index = 1, activeCount do
        local offset = (index - 1) * 4
        local title = activeValues[offset + 1]
        local isComplete = Bool(activeValues[offset + 4])
        if title and title ~= "" then
            local entry = AcquireLiveEntry(entries)
            entry.key = MakeEntryKey("active", "", title)
            entry.name = tostring(title)
            entry.kind = "active"
            entry.subtype = ""
            entry.icon = isComplete and "Interface\\GossipFrame\\ActiveQuestIcon" or "Interface\\GossipFrame\\IncompleteQuestIcon"
            entry.index = index
            entry.source = "gossip"
            entry.isComplete = isComplete
        end
    end

    local gossipValues = GetGossipOptions and { GetGossipOptions() } or {}
    local optionCount = GetNumGossipOptions and (tonumber(GetNumGossipOptions() or 0) or 0) or math.floor(#gossipValues / 2)
    for index = 1, optionCount do
        local offset = (index - 1) * 2
        local text = gossipValues[offset + 1]
        local gossipType = tostring(gossipValues[offset + 2] or "gossip")
        if text and text ~= "" then
            local entry = AcquireLiveEntry(entries)
            entry.key = MakeEntryKey("gossip", gossipType, text)
            entry.name = tostring(text)
            entry.kind = "gossip"
            entry.subtype = gossipType
            entry.icon = "Interface\\GossipFrame\\" .. gossipType .. "GossipIcon"
            entry.index = index
            entry.source = "gossip"
        end
    end

    return entries
end

local function BuildQuestGreetingEntries()
    local entries = BeginLiveEntries()

    local availableCount = GetNumAvailableQuests and (tonumber(GetNumAvailableQuests() or 0) or 0) or 0
    for index = 1, availableCount do
        local title = GetAvailableTitle and GetAvailableTitle(index) or nil
        local isTrivial, isDaily, isRepeatable = false, false, false
        if GetAvailableQuestInfo then
            local a, b, c = GetAvailableQuestInfo(index)
            isTrivial = Bool(a)
            isDaily = Bool(b)
            isRepeatable = Bool(c)
        end
        if title and title ~= "" then
            local entry = AcquireLiveEntry(entries)
            entry.key = MakeEntryKey("available", "", title)
            entry.name = tostring(title)
            entry.kind = "available"
            entry.subtype = ""
            entry.icon = "Interface\\GossipFrame\\AvailableQuestIcon"
            entry.index = index
            entry.source = "quest-greeting"
            entry.isTrivial = isTrivial
            entry.isDaily = isDaily
            entry.isRepeatable = isRepeatable
        end
    end

    local activeCount = GetNumActiveQuests and (tonumber(GetNumActiveQuests() or 0) or 0) or 0
    for index = 1, activeCount do
        local title, isComplete
        if GetActiveTitle then title, isComplete = GetActiveTitle(index) end
        isComplete = Bool(isComplete)
        if title and title ~= "" then
            local entry = AcquireLiveEntry(entries)
            entry.key = MakeEntryKey("active", "", title)
            entry.name = tostring(title)
            entry.kind = "active"
            entry.subtype = ""
            entry.icon = isComplete and "Interface\\GossipFrame\\ActiveQuestIcon" or "Interface\\GossipFrame\\IncompleteQuestIcon"
            entry.index = index
            entry.source = "quest-greeting"
            entry.isComplete = isComplete
        end
    end

    return entries
end

function IF:CaptureNPCEntries(liveEntries)
    for _, entry in ipairs(liveEntries or {}) do
        if entry.kind == "available" or entry.kind == "active" then
            self:RememberQuest(entry.name, entry)
        end
    end
    local identity = self:UpdateCurrentNPC(liveEntries)
    if not identity then
        return nil
    end

    local rule = self:GetNPCRule(identity.key)
    if not rule and self.db and self.db.npcRules and self.db.npcRules.autoSave then
        rule = self:GetOrCreateNPCRule(identity.key, identity)
    end
    if rule then
        local added = self:MergeDiscoveredEntries(rule, liveEntries)
        if added > 0 then
            self:Debug("discovered " .. tostring(added) .. " new interaction entries for " .. tostring(identity.name) .. ".")
        end
    end
    return identity
end

function IF:SetAutoSaveNPCs(enabled)
    if not self.db or not self.db.npcRules then
        return
    end
    self.db.npcRules.autoSave = enabled and true or false
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:GetAutoSaveNPCs()
    return self.db and self.db.npcRules and self.db.npcRules.autoSave and true or false
end

function IF:ResolveAutomationEntry(liveEntry, rule, savedEntry, forcedAction)
    if not liveEntry then
        return false, "missing interaction", "safety", nil
    end

    local master, masterReason = self:CanAutomationMasterRun()
    if not master then
        return false, masterReason, "master", forcedAction or EntryAction(liveEntry)
    end

    local action = forcedAction or EntryAction(liveEntry)
    if not action then
        return false, "unsupported interaction type", "safety", nil
    end

    if self:IsNPCExcluded(self.currentNPC) then
        return false, "this NPC is on the Never Automate safety list", "NPC safety exclusion", action
    end

    if liveEntry.kind == "active" and liveEntry.isComplete == false then
        return false, "quest is not complete", "safety", action
    end

    if liveEntry.kind == "available" or liveEntry.kind == "active" then
        local qrule = self:GetQuestRule(liveEntry.name)
        if qrule and qrule.excluded then
            return false, "this quest is marked Never Automate", "Quest Rule safety", action
        end
        local requirementsOK, requirementReason = self:HasKnownQuestRequirements(liveEntry.name)
        if not requirementsOK then
            return false, requirementReason, "repeatable quest requirements", action
        end
    end

    -- Explicit per-NPC interaction choices are the strongest positive user intent.
    if rule and rule.enabled ~= false and savedEntry then
        if savedEntry.state == "on" then
            return true, "specific interaction is Auto", "specific NPC entry", action
        elseif savedEntry.state == "off" then
            return false, "specific interaction is Skip", "specific NPC entry", action
        end

        if savedEntry.new then
            local policy = rule.unknownPolicy or self:GetDefaultUnknownPolicy()
            if policy == "manual" then
                return false, "new interaction is kept manual", "new-option policy", action
            elseif policy == "ignore" then
                return false, "new interaction is ignored", "new-option policy", action
            end
        end
    end

    -- Quest Rules apply regardless of which NPC presents the quest.
    if liveEntry.kind == "available" or liveEntry.kind == "active" then
        local qrule = self:GetQuestRule(liveEntry.name)
        if qrule then
            local state = qrule[action]
            if state == "on" then
                return true, "quest behavior is Auto", "Quest Rule", action
            elseif state == "off" then
                return false, "quest behavior is Manual", "Quest Rule", action
            end
        end
    end

    -- Trivial quests require an explicit per-entry/quest override or the global option.
    if liveEntry.kind == "available" and liveEntry.isTrivial == true
        and not (self.db and self.db.automation and self.db.automation.acceptTrivialQuests) then
        return false, "trivial quest auto-accept is Off", "trivial quest safety", action
    end

    if rule and rule.enabled ~= false and rule.actions then
        local state = rule.actions[action] or "inherit"
        if state == "on" then
            return true, "NPC behavior is Auto", "NPC rule", action
        elseif state == "off" then
            return false, "NPC behavior is Manual", "NPC rule", action
        end
    end

    local globalEnabled = self.db and self.db.automation and self.db.automation[action] and true or false
    if globalEnabled then
        return true, "global automation is On", "global setting", action
    end
    return false, "global automation is Off", "global setting", action
end

function IF:GetNPCRuleEntryDecision(rule, savedEntry, liveEntry)
    local allowed, reason = self:ResolveAutomationEntry(liveEntry, rule, savedEntry)
    return allowed, reason
end

function IF:TryNPCRulePriority(liveEntries)
    local identity = self.currentNPC
    if not identity then
        return false, false
    end

    local rule = self:GetNPCRule(identity.key)
    if not rule or rule.enabled == false or not rule.entries or #rule.entries.order == 0 then
        return false, false
    end

    local master, masterReason = self:CanAutomationMasterRun()
    if not master then
        self:RecordAutomationDecision("NPC priority paused: " .. tostring(masterReason), "blocked", "master")
        return false, true, masterReason
    end

    self.liveByKeyScratch = self.liveByKeyScratch or {}
    local liveByKey = self.liveByKeyScratch
    for key in pairs(liveByKey) do liveByKey[key] = nil end
    local hasMatchingSavedEntry = false
    local firstBlockedReason, firstBlockedSource, firstBlockedAction, firstBlockedTarget
    for _, liveEntry in ipairs(liveEntries or {}) do
        liveByKey[liveEntry.key] = liveEntry
    end

    for _, entryKey in ipairs(rule.entries.order) do
        local saved = rule.entries.map[entryKey]
        local live = liveByKey[entryKey]
        if saved and live then
            hasMatchingSavedEntry = true
            local allowed, reason, source, action = self:ResolveAutomationEntry(live, rule, saved)
            if allowed then
                local description = "Selected " .. EntryKindLabel(live) .. ": " .. tostring(live.name)
                local acted = self:PerformAutomationAction(
                    "npc-entry:" .. tostring(identity.key) .. ":" .. tostring(entryKey),
                    description,
                    SelectLiveEntry,
                    source .. " - " .. reason,
                    action,
                    live.name,
                    live
                )
                return acted, true
            elseif not firstBlockedReason then
                firstBlockedReason = reason
                firstBlockedSource = source
                firstBlockedAction = action
                firstBlockedTarget = live.name
            end
        end
    end

    if hasMatchingSavedEntry then
        local reason = firstBlockedReason or "no priority entry is eligible"
        self:RecordAutomationDecision(
            "NPC priority left the interaction manual: " .. tostring(reason),
            "manual",
            firstBlockedSource or "NPC priority",
            firstBlockedAction,
            firstBlockedTarget
        )
        return false, true
    end
    return false, false
end

function IF:GetQuestScreenEntryDecision(action, kind, title)
    local identity = self.currentNPC
    local rule = identity and self:GetNPCRule(identity.key) or nil
    local metadata = self:GetQuestMetadata(title or "") or {}
    local liveEntry = {
        key = MakeEntryKey(kind, "", title or ""),
        name = tostring(title or "Quest"),
        kind = kind,
        subtype = "",
        isTrivial = metadata.isTrivial and true or false,
        isDaily = metadata.isDaily and true or false,
        isRepeatable = metadata.isRepeatable and true or false,
        -- Completeness is verified by QUEST_PROGRESS itself. nil means unknown here.
        isComplete = nil,
    }
    local saved = nil
    if rule and title and title ~= "" and rule.entries and rule.entries.map then
        saved = rule.entries.map[liveEntry.key]
    end
    return self:ResolveAutomationEntry(liveEntry, rule, saved, action)
end

local function CountLiveKind(entries, kind)
    local count = 0
    for _, entry in ipairs(entries or {}) do
        if entry.kind == kind then
            count = count + 1
        end
    end
    return count
end

local function FirstLiveEntry(entries, kind, onlyComplete)
    for _, entry in ipairs(entries or {}) do
        if entry.kind == kind and (not onlyComplete or entry.isComplete) then
            return entry
        end
    end
    return nil
end

local function IsSafeFallbackGossipEntry(entry)
    if not entry or entry.kind ~= "gossip" then
        return false, "not a gossip/service entry"
    end
    local subtype = string.lower(tostring(entry.subtype or "gossip"))
    if SAFE_FALLBACK_GOSSIP_TYPES[subtype] then
        return true, subtype
    end
    return false, subtype
end

local function GlobalPriorityKeyForEntry(entry)
    if not entry then return nil end
    if entry.kind == "active" and entry.isComplete then return "completedQuest" end
    if entry.kind == "available" then return "availableQuest" end
    if entry.kind == "gossip" then
        local subtype = string.lower(tostring(entry.subtype or "gossip"))
        if GLOBAL_PRIORITY_LABELS[subtype] then return subtype end
        if SAFE_FALLBACK_GOSSIP_TYPES[subtype] then return "gossip" end
    end
    return nil
end

function IF:TryGlobalPriority(liveEntries)
    local rule = self.currentNPC and self:GetNPCRule(self.currentNPC.key) or nil
    local firstBlockedReason, firstBlockedSource, firstBlockedAction, firstBlockedTarget
    for _, priorityKey in ipairs(self:GetGlobalPriority()) do
        local candidateCount = 0
        for _, entry in ipairs(liveEntries or {}) do
            if GlobalPriorityKeyForEntry(entry) == priorityKey then candidateCount = candidateCount + 1 end
        end
        if candidateCount > 0 then
            if priorityKey ~= "availableQuest" and priorityKey ~= "completedQuest" and candidateCount > 1 then
                local reason = "multiple " .. string.lower(self:GetGlobalPriorityLabel(priorityKey)) .. " choices are available"
                self:RecordAutomationDecision("Global priority left the interaction manual: " .. reason, "manual", "global priority ambiguity", "simpleGossip")
                return false, true
            else
                for _, entry in ipairs(liveEntries or {}) do
                    if GlobalPriorityKeyForEntry(entry) == priorityKey then
                        local saved = rule and rule.entries and rule.entries.map and rule.entries.map[entry.key] or nil
                        local allowed, reason, source, action = self:ResolveAutomationEntry(entry, rule, saved)
                        if allowed and entry.kind == "gossip" then
                            local safe, subtype = IsSafeFallbackGossipEntry(entry)
                            if not safe and not (saved and saved.state == "on") then
                                allowed = false
                                reason = "service type is not on the safe fallback list: " .. tostring(subtype)
                                source = "service safety"
                            end
                        end
                        if allowed then
                            local description = "Selected " .. EntryKindLabel(entry) .. ": " .. tostring(entry.name)
                            return self:PerformAutomationAction(
                                "global-priority:" .. tostring(priorityKey) .. ":" .. tostring(entry.index or entry.key),
                                description,
                                SelectLiveEntry,
                                source .. " - " .. reason,
                                action,
                                entry.name,
                                entry
                            ), true
                        elseif not firstBlockedReason then
                            firstBlockedReason, firstBlockedSource, firstBlockedAction, firstBlockedTarget = reason, source, action, entry.name
                        end
                    end
                end
            end
        end
    end
    if firstBlockedReason then
        self:RecordAutomationDecision("Global priority left the interaction manual: " .. tostring(firstBlockedReason), "manual", firstBlockedSource or "global priority", firstBlockedAction, firstBlockedTarget)
        return false, true
    end
    return false, false
end

function IF:HandleGossipAutomation()
    local entries = BuildGossipEntries()
    self:CaptureNPCEntries(entries)

    local master, masterReason = self:CanAutomationMasterRun()
    if not master then
        self:RecordAutomationDecision("No automatic action: " .. tostring(masterReason), "blocked", "master")
        return false
    end

    local acted, handled = self:TryNPCRulePriority(entries)
    if handled then return acted end

    acted, handled = self:TryGlobalPriority(entries)
    if handled then return acted end

    if #entries > 0 then
        self:RecordAutomationDecision("No automatic action matched the current gossip/quest entries", "manual", "settings and safety")
    end
    return false
end

function IF:HandleQuestGreetingAutomation()
    local entries = BuildQuestGreetingEntries()
    self:CaptureNPCEntries(entries)

    local master, masterReason = self:CanAutomationMasterRun()
    if not master then
        self:RecordAutomationDecision("No automatic action: " .. tostring(masterReason), "blocked", "master")
        return false
    end

    local acted, handled = self:TryNPCRulePriority(entries)
    if handled then return acted end

    acted, handled = self:TryGlobalPriority(entries)
    if handled then return acted end

    if #entries > 0 then
        self:RecordAutomationDecision("No automatic action matched the current quest list", "manual", "settings and safety")
    end
    return false
end

function IF:HandleQuestDetailAutomation()
    self:UpdateCurrentNPC(self.currentLiveNPCEntries)
    local title = GetTitleText and GetTitleText() or nil
    self.currentQuestTitle = title
    if title then self:RememberQuest(title) end
    local canAccept, reason, source, action = self:GetQuestScreenEntryDecision("acceptQuests", "available", title)
    if not canAccept then
        self:RecordAutomationDecision(
            "Left quest acceptance manual: " .. tostring(reason),
            "manual",
            source,
            action or "acceptQuests",
            title
        )
        return false
    end
    if not AcceptQuest then
        self:RecordAutomationDecision("Cannot accept quest because the client action is unavailable", "blocked", "client API", "acceptQuests", title)
        return false
    end

    return self:PerformAutomationAction(
        "quest-detail:" .. tostring(title or "unknown"),
        "Accepted quest" .. (title and (": " .. tostring(title)) or ""),
        function()
            AcceptQuest()
            return true
        end,
        source .. " - " .. reason,
        action or "acceptQuests",
        title
    )
end

function IF:HandleQuestProgressAutomation()
    self:UpdateCurrentNPC(self.currentLiveNPCEntries)
    local title = GetTitleText and GetTitleText() or nil
    self.currentQuestTitle = title
    if title then self:RememberQuest(title) end
    local learned, requirementInfo = self:CaptureQuestRequirements(title)
    if not learned and requirementInfo == "required item data is still loading" then
        self:RecordAutomationDecision("Left quest progress manual while required item data is loading", "manual", "repeatable quest requirements", "turnInQuests", title)
        return false
    end
    local canTurnIn, reason, source, action = self:GetQuestScreenEntryDecision("turnInQuests", "active", title)
    if not canTurnIn then
        self:RecordAutomationDecision(
            "Left quest progress manual: " .. tostring(reason),
            "manual",
            source,
            action or "turnInQuests",
            title
        )
        return false
    end

    if not IsQuestCompletable or not IsQuestCompletable() then
        self:RecordAutomationDecision(
            "Left quest manual because its objectives are not complete" .. (title and (": " .. tostring(title)) or ""),
            "manual",
            "quest state safety",
            "turnInQuests",
            title
        )
        return false
    end
    if not CompleteQuest then
        self:RecordAutomationDecision("Cannot advance completed quest because the client action is unavailable", "blocked", "client API", "turnInQuests", title)
        return false
    end

    return self:PerformAutomationAction(
        "quest-progress:" .. tostring(title or "unknown"),
        "Advanced completed quest" .. (title and (": " .. tostring(title)) or ""),
        function()
            CompleteQuest()
            return true
        end,
        source .. " - " .. reason,
        action or "turnInQuests",
        title
    )
end

function IF:HandleQuestCompleteAutomation()
    self:UpdateCurrentNPC(self.currentLiveNPCEntries)
    self:RefreshVendorRewardHint(true)

    local title = GetTitleText and GetTitleText() or nil
    self.currentQuestTitle = title
    if title then self:RememberQuest(title) end
    local canTurnIn, reason, source, action = self:GetQuestScreenEntryDecision("turnInQuests", "active", title)
    if not canTurnIn then
        self:RecordAutomationDecision(
            "Left quest completion manual: " .. tostring(reason),
            "manual",
            source,
            action or "turnInQuests",
            title
        )
        return false
    end

    local choices = GetNumQuestChoices and (tonumber(GetNumQuestChoices() or 0) or 0) or 0
    if choices > 1 then
        self:RecordAutomationDecision(
            "Left reward choice manual because " .. tostring(choices) .. " selectable rewards are available" .. (title and (" for " .. tostring(title)) or ""),
            "manual",
            "reward safety",
            "turnInQuests",
            title
        )
        return false
    end

    if not GetQuestReward then
        self:RecordAutomationDecision("Cannot finish quest because the client reward action is unavailable", "blocked", "client API", "turnInQuests", title)
        return false
    end
    return self:PerformAutomationAction(
        "quest-reward:" .. tostring(title or "unknown"),
        "Completed quest turn-in" .. (title and (": " .. tostring(title)) or ""),
        function()
            GetQuestReward(1)
            return true
        end,
        source .. " - " .. reason,
        action or "turnInQuests",
        title
    )
end

function IF:FormatCopper(copper)
    copper = math.max(0, tonumber(copper or 0) or 0)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local bronze = copper % 100
    if gold > 0 then
        return tostring(gold) .. "g " .. tostring(silver) .. "s " .. tostring(bronze) .. "c"
    elseif silver > 0 then
        return tostring(silver) .. "s " .. tostring(bronze) .. "c"
    end
    return tostring(bronze) .. "c"
end

function IF:GetRewardAnimationSpeed()
    local speed = self.db and self.db.rewards and self.db.rewards.animationSpeed or "normal"
    if not REWARD_SPEED_VALUES[speed] then
        speed = "normal"
    end
    return speed
end

function IF:CycleRewardAnimationSpeed()
    if not self.db or not self.db.rewards then
        return "normal"
    end
    local current = self:GetRewardAnimationSpeed()
    local nextValue = REWARD_SPEED_ORDER[1]
    for index, value in ipairs(REWARD_SPEED_ORDER) do
        if value == current then
            nextValue = REWARD_SPEED_ORDER[(index % #REWARD_SPEED_ORDER) + 1]
            break
        end
    end
    self.db.rewards.animationSpeed = nextValue
    self:RefreshVendorRewardHint(false)
    if self.RefreshOptions then self:RefreshOptions() end
    return nextValue
end

function IF:GetRewardAnimationSpeedLabel()
    return REWARD_SPEED_LABELS[self:GetRewardAnimationSpeed()] or "Normal"
end

function IF:GetRewardAnimationIntensity()
    local intensity = self.db and self.db.rewards and self.db.rewards.animationIntensity or "normal"
    if not REWARD_INTENSITY_VALUES[intensity] then
        intensity = "normal"
    end
    return intensity
end

function IF:CycleRewardAnimationIntensity()
    if not self.db or not self.db.rewards then
        return "normal"
    end
    local current = self:GetRewardAnimationIntensity()
    local nextValue = REWARD_INTENSITY_ORDER[1]
    for index, value in ipairs(REWARD_INTENSITY_ORDER) do
        if value == current then
            nextValue = REWARD_INTENSITY_ORDER[(index % #REWARD_INTENSITY_ORDER) + 1]
            break
        end
    end
    self.db.rewards.animationIntensity = nextValue
    self:RefreshVendorRewardHint(false)
    if self.RefreshOptions then self:RefreshOptions() end
    return nextValue
end

function IF:GetRewardAnimationIntensityLabel()
    return REWARD_INTENSITY_LABELS[self:GetRewardAnimationIntensity()] or "Normal"
end

function IF:CreateVendorHintFrame()
    if self.vendorHintFrame then
        return self.vendorHintFrame
    end

    local frame = CreateFrame("Frame", "InteractionFrameVendorRewardHint", UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetWidth(36)
    frame:SetHeight(36)
    frame:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    frame:SetBackdropBorderColor(1, 0.82, 0, 0.75)
    frame:Hide()

    frame.sparkles = {}
    for index = 1, 12 do
        local texture = frame:CreateTexture(nil, "OVERLAY")
        texture:SetTexture("Interface\\ItemSocketingFrame\\UI-ItemSockets")
        texture:SetTexCoord(0.3984375, 0.4453125, 0.40234375, 0.44921875)
        texture:SetBlendMode("ADD")
        texture:SetWidth(12)
        texture:SetHeight(12)
        frame.sparkles[index] = texture
    end

    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetText("Best vendor")
    frame.label = label

    frame.animationClock = 0
    frame:SetScript("OnUpdate", function(selfFrame, elapsed)
        if not selfFrame:IsShown() then
            return
        end
        local animate = IF.db and IF.db.rewards and IF.db.rewards.animateBestVendor
        local r, g, b, a = IF:GetAppearanceColor("highlightColor")
        local intensityKey = IF:GetRewardAnimationIntensity()
        local intensity = REWARD_INTENSITY_VALUES[intensityKey] or 1
        local sparkleSize = 11 * intensity
        local sparkleAlpha = math.min(1, 0.72 * intensity)

        for _, sparkle in ipairs(selfFrame.sparkles) do
            sparkle:SetWidth(sparkleSize)
            sparkle:SetHeight(sparkleSize)
            sparkle:SetVertexColor(r, g, b, sparkleAlpha)
            if animate then sparkle:Show() else sparkle:Hide() end
        end

        if not animate then
            selfFrame:SetBackdropBorderColor(r, g, b, 0.95)
            return
        end

        selfFrame:SetBackdropBorderColor(r, g, b, math.max(0.30, tonumber(a or 0.30) or 0.30))
        local speed = REWARD_SPEED_VALUES[IF:GetRewardAnimationSpeed()] or REWARD_SPEED_VALUES.normal
        selfFrame.animationClock = (selfFrame.animationClock + elapsed * speed) % 1

        local width = math.max(1, selfFrame:GetWidth())
        local height = math.max(1, selfFrame:GetHeight())
        local perimeter = (width + height) * 2
        for index, sparkle in ipairs(selfFrame.sparkles) do
            local phase = (selfFrame.animationClock + ((index - 1) / #selfFrame.sparkles)) % 1
            local distance = phase * perimeter
            local x, y
            if distance <= width then
                x = -width / 2 + distance
                y = height / 2
            elseif distance <= width + height then
                x = width / 2
                y = height / 2 - (distance - width)
            elseif distance <= (width * 2) + height then
                x = width / 2 - (distance - width - height)
                y = -height / 2
            else
                x = -width / 2
                y = -height / 2 + (distance - (width * 2) - height)
            end
            sparkle:ClearAllPoints()
            sparkle:SetPoint("CENTER", selfFrame, "CENTER", x, y)
        end
    end)

    self.vendorHintFrame = frame
    return frame
end

function IF:GetRewardValueLabel(target)
    self.rewardValueLabels = self.rewardValueLabels or {}
    if self.rewardValueLabels[target] then
        return self.rewardValueLabels[target]
    end
    local label = target:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", -4, 3)
    label:SetJustifyH("RIGHT")
    label:Hide()
    self.rewardValueLabels[target] = label
    return label
end

function IF:HideRewardValueLabels()
    if not self.rewardValueLabels then
        return
    end
    for _, label in pairs(self.rewardValueLabels) do
        label:Hide()
    end
end

function IF:HideVendorRewardHint()
    if self.vendorHintFrame then
        self.vendorHintFrame:Hide()
    end
    self:HideRewardValueLabels()
    self.bestVendorReward = nil
end

function IF:GetVendorRewardValues()
    local count = GetNumQuestChoices and (tonumber(GetNumQuestChoices() or 0) or 0) or 0
    if count <= 0 or not GetQuestItemLink or not GetQuestItemInfo or not GetItemInfo then
        return nil, "not-applicable"
    end

    local values = {}
    for index = 1, count do
        local link = GetQuestItemLink("choice", index)
        local _, _, quantity = GetQuestItemInfo("choice", index)
        quantity = tonumber(quantity or 1) or 1
        if not link then
            return nil, "item-data-pending"
        end
        local sellPrice = select(11, GetItemInfo(link))
        if sellPrice == nil then
            return nil, "item-data-pending"
        end
        values[index] = (tonumber(sellPrice) or 0) * quantity
    end
    return values
end

function IF:FindBestVendorReward(values)
    if type(values) ~= "table" then
        values = self:GetVendorRewardValues()
    end
    if type(values) ~= "table" then
        return nil, "not-applicable"
    end

    local bestIndex, bestPrice = nil, -1
    for index, total in ipairs(values) do
        if total > bestPrice then
            bestIndex = index
            bestPrice = total
        end
    end
    return bestIndex, bestPrice
end

function IF:RefreshRewardValueLabels(values)
    self:HideRewardValueLabels()
    if not self.db or not self.db.rewards or not self.db.rewards.showVendorValues then
        return
    end
    local rewardFrames = self.GetRewardChoiceFrames and self:GetRewardChoiceFrames() or {}
    local lr, lg, lb = self:GetAppearanceColor("labelColor")
    for index, target in ipairs(rewardFrames) do
        local value = values and values[index]
        if target and value ~= nil then
            local label = self:GetRewardValueLabel(target)
            label:SetText(self:FormatCopper(value))
            label:SetTextColor(lr, lg, lb)
            label:Show()
        end
    end
end

function IF:StopVendorHintRetry()
    self.vendorHintRetries = 0
    self.vendorHintRetryElapsed = 0
    if self.automationEventFrame then
        self.automationEventFrame:SetScript("OnUpdate", nil)
    end
end

function IF:StartVendorHintRetry(count)
    self.vendorHintRetries = math.max(0, tonumber(count or 0) or 0)
    self.vendorHintRetryElapsed = 0
    local frame = self.automationEventFrame
    if not frame or self.vendorHintRetries <= 0 then
        return
    end
    frame:SetScript("OnUpdate", function(selfFrame, elapsed)
        IF.vendorHintRetryElapsed = (IF.vendorHintRetryElapsed or 0) + (elapsed or 0)
        if IF.vendorHintRetryElapsed < 0.20 then
            return
        end
        IF.vendorHintRetryElapsed = 0
        IF.vendorHintRetries = (IF.vendorHintRetries or 0) - 1
        IF:RefreshVendorRewardHint(false)
        if not IF.vendorHintRetries or IF.vendorHintRetries <= 0 then
            IF:StopVendorHintRetry()
        end
    end)
end

function IF:RefreshVendorRewardHint(startRetry)
    if not self:IsEnabled() or not self.db or not self.db.rewards or (self.IsVisualCompatibilityMode and self:IsVisualCompatibilityMode()) then
        self:HideVendorRewardHint()
        self:StopVendorHintRetry()
        return
    end

    local wantsHighlight = self.db.rewards.highlightBestVendor and true or false
    local wantsValues = self.db.rewards.showVendorValues and true or false
    if not wantsHighlight and not wantsValues then
        self:HideVendorRewardHint()
        self:StopVendorHintRetry()
        return
    end

    if not (QuestFrameRewardPanel and QuestFrameRewardPanel:IsShown()) then
        self:HideVendorRewardHint()
        self:StopVendorHintRetry()
        return
    end

    local values, reason = self:GetVendorRewardValues()
    if not values then
        self:HideVendorRewardHint()
        if reason == "item-data-pending" and startRetry then
            self:StartVendorHintRetry(8)
        end
        return
    end

    if self.vendorHintRetries and self.vendorHintRetries > 0 then
        self:StopVendorHintRetry()
    end
    self:RefreshRewardValueLabels(values)
    if not wantsHighlight or #values <= 1 then
        if self.vendorHintFrame then self.vendorHintFrame:Hide() end
        self:StopVendorHintRetry()
        return
    end

    local index, bestPrice = self:FindBestVendorReward(values)
    local rewardFrames = self.GetRewardChoiceFrames and self:GetRewardChoiceFrames() or {}
    local target = index and (rewardFrames[index] or _G["QuestInfoItem" .. tostring(index)]) or nil
    if not target or not target:IsVisible() then
        if self.vendorHintFrame then self.vendorHintFrame:Hide() end
        return
    end

    local iconTarget = _G["QuestInfoItem" .. tostring(index) .. "IconTexture"] or target
    local frame = self:CreateVendorHintFrame()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", iconTarget, "TOPLEFT", -4, 4)
    frame:SetPoint("BOTTOMRIGHT", iconTarget, "BOTTOMRIGHT", 4, -4)

    local r, g, b, a = self:GetAppearanceColor("highlightColor")
    frame:SetBackdropBorderColor(r, g, b, self.db.rewards.animateBestVendor and math.max(0.30, a or 0.30) or 0.95)
    local lr, lg, lb = self:GetAppearanceColor("labelColor")
    frame.label:SetTextColor(lr, lg, lb)
    frame.label:ClearAllPoints()
    frame.label:SetPoint("BOTTOMLEFT", target, "TOPLEFT", 2, 2)
    frame.label:SetText("Best vendor: " .. self:FormatCopper(bestPrice))
    frame:Show()

    self.bestVendorReward = { index = index, value = bestPrice }
    self.vendorHintRetries = 0
end

function IF:GetAutomationStatusText()
    if not self.db or not self.db.automation then
        return "Automation unavailable"
    end
    if not self.db.automation.enabled then
        return "Automation engine: Off"
    end
    if self.IsInteractionAutomationPaused and self:IsInteractionAutomationPaused() then
        return "Automation engine: Paused from gossip toolbar"
    end
    if self:IsAutomationSuppressed() then
        return "Automation engine: Suppressed (" .. self:GetAutomationModifierKey() .. " held)"
    end
    if self:IsAutomationActivationMissing() then
        return "Automation engine: Waiting for " .. self:GetAutomationModifierKey() .. " (Hold to Activate)"
    end
    if self.db.automation.dryRun then
        return "Automation engine: Dry run (no automatic clicks)"
    end
    return "Automation engine: On"
end

function IF:PrintAutomationStatus()
    self:Print(self:GetAutomationStatusText(), true)
    for _, action in ipairs(self:GetRuleActionOrder()) do
        local value, source = self:GetEffectiveAutomationSetting(action)
        self:Print("  " .. self:GetRuleActionLabel(action) .. ": " .. (value and "On" or "Off") .. " [" .. source .. "]", true)
    end
    if self.currentNPC then
        self:Print("current NPC: " .. tostring(self.currentNPC.name) .. (self.currentNPC.id and (" (ID " .. tostring(self.currentNPC.id) .. ")") or ""), true)
    end
    if self.lastAutomationRecord then
        self:Print("last automation decision: " .. self:FormatAutomationHistoryRecord(self.lastAutomationRecord), true)
    elseif self.lastAutomationDecision then
        self:Print("last automation decision: " .. self.lastAutomationDecision, true)
    end
end

function IF:PrintCurrentNPC()
    local identity = self:UpdateCurrentNPC(self.currentLiveNPCEntries) or self.currentNPC
    if not identity then
        self:Print("no current NPC interaction detected.", true)
        return
    end
    self:Print("NPC: " .. tostring(identity.name) .. (identity.id and (" | ID " .. tostring(identity.id)) or " | ID unavailable") .. " | rule key " .. tostring(identity.key), true)
    local rule = self:GetNPCRule(identity.key)
    if not rule then
        self:Print("NPC rule: none (global automation settings apply).", true)
        return
    end
    self:Print("NPC rule: " .. (rule.enabled == false and "Disabled" or "Enabled") .. " | new-option policy: " .. self:GetUnknownPolicyLabel(rule.unknownPolicy) .. " | entries: " .. tostring(#rule.entries.order) .. " | new: " .. tostring(self:GetNPCRuleNewEntryCount(identity.key)), true)
    for _, action in ipairs(self:GetRuleActionOrder()) do
        self:Print("  " .. self:GetRuleActionLabel(action) .. ": " .. self:GetNPCRuleActionStateLabel(self:GetNPCRuleActionState(identity.key, action)), true)
    end
end

function IF:ResetAutomationRuntime()
    self.currentNPC = nil
    self.currentLiveNPCEntries = nil
    self.currentQuestTitle = nil
    self.selectedNPCRuleKey = nil
    self.selectedQuestRuleKey = nil
    self.lastAutomationDecision = nil
    self.lastAutomationRecord = nil
    self.lastAutomationSignature = nil
    self.lastAutomationTime = nil
    self.automationHistory = {}
    self:StopVendorHintRetry()
    self:HideVendorRewardHint()
end

function IF:InitializeAutomation()
    if self.automationInitialized then
        return
    end
    self.automationInitialized = true
    self.automationHistory = {}
    self:PruneQuestRequirements(self:EnsureQuestRules())

    local frame = CreateFrame("Frame", "InteractionFrameAutomationEvents", UIParent)
    self.automationEventFrame = frame
    local events = {
        "GOSSIP_SHOW",
        "GOSSIP_CLOSED",
        "QUEST_GREETING",
        "QUEST_DETAIL",
        "QUEST_PROGRESS",
        "QUEST_COMPLETE",
        "QUEST_FINISHED",
        "QUEST_ITEM_UPDATE",
    }
    for _, eventName in ipairs(events) do
        frame:RegisterEvent(eventName)
    end

    frame:SetScript("OnEvent", function(_, eventName)
        if eventName == "GOSSIP_SHOW" then
            IF:HandleGossipAutomation()
        elseif eventName == "QUEST_GREETING" then
            IF:HandleQuestGreetingAutomation()
        elseif eventName == "QUEST_DETAIL" then
            IF:HandleQuestDetailAutomation()
        elseif eventName == "QUEST_PROGRESS" then
            IF:HandleQuestProgressAutomation()
        elseif eventName == "QUEST_COMPLETE" then
            IF:HandleQuestCompleteAutomation()
        elseif eventName == "QUEST_ITEM_UPDATE" then
            if IF.currentQuestTitle then IF:CaptureQuestRequirements(IF.currentQuestTitle) end
        elseif eventName == "GOSSIP_CLOSED" or eventName == "QUEST_FINISHED" then
            IF:HideVendorRewardHint()
            IF:StopVendorHintRetry()
            IF.currentLiveNPCEntries = nil
        end
    end)

end
