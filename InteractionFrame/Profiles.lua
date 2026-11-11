-- InteractionFrame - named profiles and safe text transfer
-- Target client: World of Warcraft 3.3.5a (Interface 30300)
-- Transfer format is data-only. Imported text is parsed; it is never executed as Lua.

local IF = _G.InteractionFrame
if not IF then
    return
end

local PROFILE_FORMAT_VERSION = 1
local MAX_IMPORT_BYTES = 1500000
local MAX_IMPORT_LINES = 25000
local MAX_PROFILE_NAME = 40

local PROFILE_KEYS = {
    "general",
    "input",
    "automation",
    "safety",
    "rewards",
    "npcRules",
    "questRules",
    "diagnostics",
    "appearance",
    "gossip",
}

local PROFILE_KEY_SET = {}
for _, key in ipairs(PROFILE_KEYS) do
    PROFILE_KEY_SET[key] = true
end

local PROFILE_SECTION_LABELS = {
    general = "General",
    input = "Keys & interaction",
    automation = "Automation",
    safety = "Safety",
    rewards = "Reward assistance",
    npcRules = "NPC Rules",
    questRules = "Quest Rules",
    diagnostics = "Diagnostics",
    appearance = "Appearance",
    gossip = "Gossip Menu",
}


local function Trim(value)
    value = tostring(value or "")
    value = string.gsub(value, "^%s+", "")
    value = string.gsub(value, "%s+$", "")
    return value
end

local function MergeMissing(target, source)
    for key, value in pairs(source or {}) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            MergeMissing(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

local function SortedKeys(source)
    local keys = {}
    for key in pairs(source or {}) do
        table.insert(keys, key)
    end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta == tb then
            if ta == "number" then
                return a < b
            end
            return tostring(a) < tostring(b)
        end
        return ta < tb
    end)
    return keys
end

local function EncodeText(value)
    value = tostring(value or "")
    return (string.gsub(value, "([^%w%-%_%.])", function(character)
        return string.format("%%%02X", string.byte(character))
    end))
end

local function DecodeText(value)
    if type(value) ~= "string" then
        return nil, "encoded text is not a string"
    end
    local position = 1
    while true do
        local percent = string.find(value, "%", position, true)
        if not percent then break end
        local hex = string.sub(value, percent + 1, percent + 2)
        if string.len(hex) ~= 2 or not string.match(hex, "^%x%x$") then
            return nil, "invalid percent escape"
        end
        position = percent + 3
    end
    local ok = true
    local decoded = string.gsub(value, "%%(%x%x)", function(hex)
        local number = tonumber(hex, 16)
        if not number then
            ok = false
            return ""
        end
        return string.char(number)
    end)
    if not ok then
        return nil, "invalid percent escape"
    end
    return decoded
end

local function EncodePathSegment(key)
    if type(key) == "number" then
        return "n:" .. tostring(key)
    end
    return "s:" .. EncodeText(tostring(key))
end

local function DecodePathSegment(segment)
    if string.sub(segment, 1, 2) == "n:" then
        local value = tonumber(string.sub(segment, 3))
        if not value or value ~= math.floor(value) or value < -100000 or value > 100000 then
            return nil, "invalid numeric table key"
        end
        return value
    elseif string.sub(segment, 1, 2) == "s:" then
        local value, err = DecodeText(string.sub(segment, 3))
        if not value then
            return nil, err
        end
        if value == "__index" or value == "__newindex" or value == "__metatable" then
            return nil, "reserved table key"
        end
        return value
    end
    return nil, "invalid path segment"
end

local function EncodePath(path)
    local parts = {}
    for index, key in ipairs(path) do
        parts[index] = EncodePathSegment(key)
    end
    return table.concat(parts, "/")
end

local function DecodePath(encoded)
    local path = {}
    if encoded == "" then
        return nil, "empty data path"
    end
    for segment in string.gmatch(encoded, "[^/]+") do
        if #path >= 24 then
            return nil, "profile data path is too deep"
        end
        local key, err = DecodePathSegment(segment)
        if key == nil then
            return nil, err
        end
        table.insert(path, key)
    end
    if #path == 0 then
        return nil, "empty data path"
    end
    return path
end

local function SetPathValue(target, path, value)
    local cursor = target
    for index = 1, #path - 1 do
        local key = path[index]
        local existing = cursor[key]
        if existing == nil then
            existing = {}
            cursor[key] = existing
        elseif type(existing) ~= "table" then
            return false, "profile data path conflicts with a scalar value"
        end
        cursor = existing
    end
    cursor[path[#path]] = value
    return true
end

local function ValidateProfileName(name)
    name = Trim(name)
    if name == "" then
        return nil, "Enter a profile name."
    end
    if string.len(name) > MAX_PROFILE_NAME then
        return nil, "Profile names can be at most " .. tostring(MAX_PROFILE_NAME) .. " characters."
    end
    if string.find(name, "[%c]") then
        return nil, "Profile names cannot contain control characters."
    end
    return name
end

function IF:GetProfileKeys()
    return PROFILE_KEYS
end

function IF:GetProfileSectionLabel(key)
    return PROFILE_SECTION_LABELS[key] or tostring(key or "section")
end

function IF:GetProfileSectionOptions()
    local result = {}
    for _, key in ipairs(PROFILE_KEYS) do
        table.insert(result, { key = key, label = self:GetProfileSectionLabel(key) })
    end
    return result
end

function IF:GetProfileDefaultPayload()
    local payload = {}
    for _, key in ipairs(PROFILE_KEYS) do
        payload[key] = self:CopyTable(self.defaults[key] or {})
    end
    return payload
end

function IF:CaptureCurrentProfile()
    local payload = {}
    for _, key in ipairs(PROFILE_KEYS) do
        payload[key] = self:CopyTable((self.db and self.db[key]) or self.defaults[key] or {})
    end
    return payload
end

function IF:NormalizeProfilePayload(payload)
    if type(payload) ~= "table" then
        return nil, "profile payload is not a table"
    end

    local normalized = {}
    for _, key in ipairs(PROFILE_KEYS) do
        local value = payload[key]
        if value == nil then
            normalized[key] = self:CopyTable(self.defaults[key] or {})
        elseif type(value) ~= "table" then
            return nil, "profile section '" .. tostring(key) .. "' is invalid"
        else
            normalized[key] = self:CopyTable(value)
            if key == "safety" then
                local safety = normalized[key]
                if safety.modifierMode == nil or safety.modifierKey == nil then
                    local legacyModifier = string.upper(tostring(safety.suppressModifier or "SHIFT"))
                    if legacyModifier ~= "SHIFT" and legacyModifier ~= "CTRL" and legacyModifier ~= "ALT" and legacyModifier ~= "NONE" then
                        legacyModifier = "SHIFT"
                    end
                    if safety.modifierMode == nil then
                        safety.modifierMode = legacyModifier == "NONE" and "none" or "suppress"
                    end
                    if safety.modifierKey == nil then
                        safety.modifierKey = legacyModifier == "NONE" and "SHIFT" or legacyModifier
                    end
                end
            end
            MergeMissing(normalized[key], self.defaults[key] or {})
        end
    end
    return normalized
end

function IF:EnsureProfileStore()
    if not self.db then
        return
    end

    if type(self.db.profileStore) ~= "table" then
        self.db.profileStore = {}
    end
    local store = self.db.profileStore
    if type(store.items) ~= "table" then
        store.items = {}
    end
    store.active = ValidateProfileName(store.active or "Default") or "Default"

    -- The live root settings are canonical for the currently active profile.
    -- This makes upgrades from pre-profile builds safe: the user's current setup
    -- becomes the initial Default profile instead of being replaced.
    store.items[store.active] = self:CaptureCurrentProfile()

    if not next(store.items) then
        store.active = "Default"
        store.items.Default = self:CaptureCurrentProfile()
    end
end

function IF:GetActiveProfileName()
    if not self.db or type(self.db.profileStore) ~= "table" then
        return "Default"
    end
    return self.db.profileStore.active or "Default"
end

function IF:GetProfileNames()
    local result = {}
    local store = self.db and self.db.profileStore
    if store and type(store.items) == "table" then
        for name in pairs(store.items) do
            table.insert(result, name)
        end
    end
    table.sort(result, function(a, b)
        return string.lower(tostring(a)) < string.lower(tostring(b))
    end)
    return result
end

function IF:GetProfileCount()
    return #self:GetProfileNames()
end

function IF:ProfileExists(name)
    local store = self.db and self.db.profileStore
    return store and type(store.items) == "table" and store.items[name] ~= nil
end

function IF:SaveActiveProfile()
    if not self.db then
        return false
    end
    self:EnsureProfileStore()
    local store = self.db.profileStore
    store.items[store.active] = self:CaptureCurrentProfile()
    return true
end

function IF:AfterProfileApplied()
    if self.ResetAutomationRuntime then
        self:ResetAutomationRuntime()
    end
    if self.ResetGossipEnhancementRuntime then
        self:ResetGossipEnhancementRuntime()
    end
    if self.RefreshVisualStyle then
        self:RefreshVisualStyle()
    end
    if self.ResetInteractionRuntime then
        self:ResetInteractionRuntime()
    elseif self.RefreshInteractionState then
        self:RefreshInteractionState(true)
    end
    if self.RefreshQuestScrolling then
        self:RefreshQuestScrolling()
    end
    if self.RefreshVendorRewardHint then
        self:RefreshVendorRewardHint(true)
    end
    if self.RefreshGossipEnhancements then
        self:RefreshGossipEnhancements(true)
    end
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function IF:ApplyProfilePayload(payload)
    if not self.db then
        return false, "settings are not initialized"
    end
    local normalized, err = self:NormalizeProfilePayload(payload)
    if not normalized then
        return false, err
    end
    for _, key in ipairs(PROFILE_KEYS) do
        self.db[key] = self:CopyTable(normalized[key])
    end
    return true
end

function IF:SwitchProfile(name)
    name = Trim(name)
    local store = self.db and self.db.profileStore
    if not store or not store.items[name] then
        return false, "Profile not found."
    end
    if name == store.active then
        return true
    end

    self:SaveActiveProfile()
    local payload = self:CopyTable(store.items[name])
    local ok, err = self:ApplyProfilePayload(payload)
    if not ok then
        return false, err
    end
    store = self.db.profileStore
    store.active = name
    store.items[name] = self:CaptureCurrentProfile()
    self.profileUISelectedName = name
    self:AfterProfileApplied()
    self:Print("switched to profile '" .. tostring(name) .. "'.", true)
    return true
end

function IF:CreateProfile(name, sourceName)
    local valid, err = ValidateProfileName(name)
    if not valid then
        return false, err
    end
    self:EnsureProfileStore()
    local store = self.db.profileStore
    if store.items[valid] then
        return false, "A profile with that name already exists."
    end

    local payload
    if sourceName and store.items[sourceName] then
        if sourceName == store.active then
            self:SaveActiveProfile()
        end
        payload = self:CopyTable(store.items[sourceName])
    else
        payload = self:CaptureCurrentProfile()
    end
    store.items[valid] = payload
    self.profileUISelectedName = valid
    if self.RefreshOptions then self:RefreshOptions() end
    self:Print("created profile '" .. tostring(valid) .. "'.", true)
    return true, valid
end

function IF:CopyProfileSection(sourceName, targetName, sectionKey)
    self:EnsureProfileStore()
    local store = self.db.profileStore
    if not PROFILE_KEY_SET[sectionKey] then
        return false, "Unknown profile section."
    end
    if not store.items[sourceName] then
        return false, "Source profile not found."
    end
    if not store.items[targetName] then
        return false, "Target profile not found."
    end
    if sourceName == targetName then
        return false, "Source and target profiles are the same."
    end

    if sourceName == store.active then
        self:SaveActiveProfile()
    end

    local normalizedSource, normalizeErr = self:NormalizeProfilePayload(store.items[sourceName])
    if not normalizedSource then
        return false, normalizeErr or "Source profile could not be normalized."
    end
    local sourceSection = normalizedSource[sectionKey] or self.defaults[sectionKey] or {}
    store.items[targetName][sectionKey] = self:CopyTable(sourceSection)

    if targetName == store.active then
        self.db[sectionKey] = self:CopyTable(store.items[targetName][sectionKey])
        self:AfterProfileApplied()
    elseif self.RefreshOptions then
        self:RefreshOptions()
    end

    self:Print("copied " .. self:GetProfileSectionLabel(sectionKey) .. " from '" .. tostring(sourceName) .. "' to '" .. tostring(targetName) .. "'.", true)
    return true
end

function IF:RenameProfile(oldName, newName)
    local valid, err = ValidateProfileName(newName)
    if not valid then
        return false, err
    end
    self:EnsureProfileStore()
    local store = self.db.profileStore
    if not store.items[oldName] then
        return false, "Profile not found."
    end
    if oldName == valid then
        return true, valid
    end
    if store.items[valid] then
        return false, "A profile with that name already exists."
    end
    if oldName == store.active then
        self:SaveActiveProfile()
    end
    store.items[valid] = store.items[oldName]
    store.items[oldName] = nil
    if store.active == oldName then
        store.active = valid
    end
    self.profileUISelectedName = valid
    if self.RefreshOptions then self:RefreshOptions() end
    self:Print("renamed profile to '" .. tostring(valid) .. "'.", true)
    return true, valid
end

function IF:DeleteProfile(name)
    self:EnsureProfileStore()
    local store = self.db.profileStore
    if not store.items[name] then
        return false, "Profile not found."
    end
    if name == store.active then
        return false, "The active profile cannot be deleted. Switch to another profile first."
    end
    if self:GetProfileCount() <= 1 then
        return false, "At least one profile must remain."
    end
    store.items[name] = nil
    if self.profileUISelectedName == name then
        self.profileUISelectedName = store.active
    end
    if self.RefreshOptions then self:RefreshOptions() end
    self:Print("deleted profile '" .. tostring(name) .. "'.", true)
    return true
end

function IF:ResetProfile(name)
    self:EnsureProfileStore()
    local store = self.db.profileStore
    if not store.items[name] then
        return false, "Profile not found."
    end
    local payload = self:GetProfileDefaultPayload()
    store.items[name] = payload
    if name == store.active then
        local ok, err = self:ApplyProfilePayload(payload)
        if not ok then return false, err end
        self:AfterProfileApplied()
    elseif self.RefreshOptions then
        self:RefreshOptions()
    end
    self:Print("reset profile '" .. tostring(name) .. "' to defaults.", true)
    return true
end

local function FlattenTable(source, path, lines, seen)
    if seen[source] then
        return false, "cyclic profile data is not supported"
    end
    seen[source] = true

    for _, key in ipairs(SortedKeys(source)) do
        local value = source[key]
        local nextPath = {}
        for index, current in ipairs(path) do nextPath[index] = current end
        table.insert(nextPath, key)
        local valueType = type(value)
        if valueType == "table" then
            local ok, err = FlattenTable(value, nextPath, lines, seen)
            if not ok then return false, err end
        elseif valueType == "string" then
            table.insert(lines, "DATA\t" .. EncodePath(nextPath) .. "\ts\t" .. EncodeText(value))
        elseif valueType == "number" then
            table.insert(lines, "DATA\t" .. EncodePath(nextPath) .. "\tn\t" .. tostring(value))
        elseif valueType == "boolean" then
            table.insert(lines, "DATA\t" .. EncodePath(nextPath) .. "\tb\t" .. (value and "1" or "0"))
        elseif value ~= nil then
            return false, "unsupported profile value type: " .. tostring(valueType)
        end
    end

    seen[source] = nil
    return true
end

function IF:ExportProfile(name)
    self:EnsureProfileStore()
    local store = self.db.profileStore
    name = name or store.active
    if not store.items[name] then
        return nil, "Profile not found."
    end
    if name == store.active then
        self:SaveActiveProfile()
    end

    local lines = {
        "INTERACTIONFRAME_PROFILE\t" .. tostring(PROFILE_FORMAT_VERSION),
        "NAME\t" .. EncodeText(name),
        "ADDON\t" .. EncodeText(self.version or "unknown"),
    }
    local ok, err = FlattenTable(store.items[name], {}, lines, {})
    if not ok then
        return nil, err
    end
    table.insert(lines, "END")
    return table.concat(lines, "\n")
end

function IF:ParseProfileText(text)
    if type(text) ~= "string" then
        return nil, nil, "Import text is empty."
    end
    if string.len(text) > MAX_IMPORT_BYTES then
        return nil, nil, "Import text is too large."
    end
    text = string.gsub(text, "\r\n", "\n")
    text = string.gsub(text, "\r", "\n")

    local lines = {}
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        table.insert(lines, line)
        if #lines > MAX_IMPORT_LINES then
            return nil, nil, "Import text contains too many lines."
        end
    end
    if lines[1] ~= "INTERACTIONFRAME_PROFILE\t" .. tostring(PROFILE_FORMAT_VERSION) then
        return nil, nil, "This is not a supported InteractionFrame profile string."
    end

    local name = nil
    local payload = {}
    local dataCount = 0
    local seenPaths = {}
    local foundEnd = false

    for index = 2, #lines do
        local line = lines[index]
        if line == "END" then
            foundEnd = true
            break
        elseif string.sub(line, 1, 5) == "NAME\t" then
            local decoded, err = DecodeText(string.sub(line, 6))
            if not decoded then return nil, nil, err end
            name = decoded
        elseif string.sub(line, 1, 6) == "ADDON\t" then
            -- Source version is informational. Forward-compatible validation is
            -- based on the transfer-format header and the known profile sections.
        elseif string.sub(line, 1, 5) == "DATA\t" then
            local pathText, valueType, rawValue = string.match(line, "^DATA\t([^\t]+)\t([snb])\t(.*)$")
            if not pathText then
                return nil, nil, "Malformed profile data on line " .. tostring(index) .. "."
            end
            if seenPaths[pathText] then
                return nil, nil, "Duplicate profile data path on line " .. tostring(index) .. "."
            end
            seenPaths[pathText] = true
            local path, err = DecodePath(pathText)
            if not path then return nil, nil, "Line " .. tostring(index) .. ": " .. tostring(err) end
            if type(path[1]) ~= "string" or not PROFILE_KEY_SET[path[1]] then
                return nil, nil, "Line " .. tostring(index) .. " contains an unknown profile section."
            end

            local value
            if valueType == "s" then
                value, err = DecodeText(rawValue)
                if value == nil then return nil, nil, "Line " .. tostring(index) .. ": " .. tostring(err) end
            elseif valueType == "n" then
                value = tonumber(rawValue)
                if value == nil or value ~= value or value == math.huge or value == -math.huge then
                    return nil, nil, "Invalid number on line " .. tostring(index) .. "."
                end
            elseif valueType == "b" then
                if rawValue == "1" then value = true
                elseif rawValue == "0" then value = false
                else return nil, nil, "Invalid boolean on line " .. tostring(index) .. "." end
            end

            local setOk, setErr = SetPathValue(payload, path, value)
            if not setOk then return nil, nil, "Line " .. tostring(index) .. ": " .. tostring(setErr) end
            dataCount = dataCount + 1
        elseif line ~= "" then
            return nil, nil, "Unknown profile record on line " .. tostring(index) .. "."
        end
    end

    if not foundEnd then
        return nil, nil, "Import text is incomplete (missing END marker)."
    end
    if dataCount == 0 then
        return nil, nil, "Import text does not contain profile data."
    end
    local validName = ValidateProfileName(name or "Imported Profile")
    if not validName then
        validName = "Imported Profile"
    end
    local normalized, err = self:NormalizeProfilePayload(payload)
    if not normalized then
        return nil, nil, err
    end
    return validName, normalized
end

function IF:GetUniqueProfileName(baseName)
    local valid = ValidateProfileName(baseName)
    if not valid then valid = "Imported Profile" end
    if not self:ProfileExists(valid) then
        return valid
    end
    for index = 2, 99 do
        local suffix = " (" .. tostring(index) .. ")"
        local prefix = valid
        local maxPrefix = MAX_PROFILE_NAME - string.len(suffix)
        if string.len(prefix) > maxPrefix then
            prefix = string.sub(prefix, 1, maxPrefix)
        end
        local candidate = prefix .. suffix
        if not self:ProfileExists(candidate) then
            return candidate
        end
    end
    return "Imported " .. tostring(time and time() or 1)
end

function IF:ImportProfileText(text)
    self:EnsureProfileStore()
    local sourceName, payload, err = self:ParseProfileText(text)
    if not sourceName then
        return false, err
    end
    local name = self:GetUniqueProfileName(sourceName)
    self.db.profileStore.items[name] = payload
    self.profileUISelectedName = name
    if self.RefreshOptions then self:RefreshOptions() end
    self:Print("imported profile '" .. tostring(name) .. "'. It was not activated automatically.", true)
    return true, name
end

function IF:GetProfileTransferFormatVersion()
    return PROFILE_FORMAT_VERSION
end

local logoutFrame = CreateFrame("Frame")
logoutFrame:RegisterEvent("PLAYER_LOGOUT")
logoutFrame:SetScript("OnEvent", function()
    if IF.db and IF.SaveActiveProfile then
        IF:SaveActiveProfile()
    end
end)
