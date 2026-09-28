-- Core.lua | CombatLogReminder | Retail 12.1.0
-- Dungeon-entry combat-log check. No UI here (see UI.lua), no slash handling (see Commands.lua).
-- API used: IsInInstance / GetInstanceInfo (globals), C_ChatInfo.IsLoggingCombat (query, no rate limit),
-- LoggingCombat(newState) (FrameXML global, query/set, heavily rate limited).
-- All optional calls are guarded: a missing/blocked API degrades to a WARN, never a Lua error.

local Addon = _G.CombatLogReminder
local Config = _G.CombatLogReminderConfig
local Core = {}
Addon.Core = Core

Core._lastInstanceKey = nil -- instance session already handled; reset when leaving
Core._lastWarnAt = 0 -- cooldown against duplicate events

-- Query the current combat-log state. Returns true/false, or nil when it cannot be
-- determined (API missing or rate limited).
function Core.IsLoggingEnabled()
    local chatInfo = _G.C_ChatInfo
    if chatInfo and type(chatInfo.IsLoggingCombat) == "function" then
        local ok, enabled = pcall(chatInfo.IsLoggingCombat)
        if ok and enabled ~= nil then return enabled and true or false end
    end
    -- Fallback: LoggingCombat() with zero arguments queries the state. Rate limited:
    -- returns nil instead of erroring when throttled.
    if type(_G.LoggingCombat) == "function" then
        local ok, enabled = pcall(_G.LoggingCombat)
        if ok and enabled ~= nil then return enabled and true or false end
    end
    return nil
end

-- Turn combat logging on. Returns true when the state was changed (false when rate limited).
function Core.EnableLogging()
    if type(_G.LoggingCombat) ~= "function" then
        Addon.Log("WARN", "Core", "LoggingCombat API unavailable")
        return false
    end
    local ok, result = pcall(_G.LoggingCombat, true)
    if not ok then
        Addon.Log("WARN", "Core", "LoggingCombat(true) failed: %s", tostring(result))
        return false
    end
    return result and true or false
end

function Core.IsCheckEnabled()
    local db = _G.CombatLogReminderDB
    return not (db and db.enabled == false)
end

function Core.SetCheckEnabled(on)
    local db = _G.CombatLogReminderDB or Addon.EnsureDB()
    db.enabled = on and true or false
    return db.enabled
end

function Core.IsSoundEnabled()
    local db = _G.CombatLogReminderDB
    return not (db and db.sound == false)
end

function Core.SetSoundEnabled(on)
    local db = _G.CombatLogReminderDB or Addon.EnsureDB()
    db.sound = on and true or false
    return db.sound
end

function Core.IsHighlightEnabled()
    local db = _G.CombatLogReminderDB
    return not (db and db.highlight == false)
end

function Core.SetHighlightEnabled(on)
    local db = _G.CombatLogReminderDB or Addon.EnsureDB()
    db.highlight = on and true or false
    return db.highlight
end

-- Rules live in db.rules: macro name -> its own trigger set ("" = auto rule).
-- A rule is active when at least one trigger is on; rules with nothing on are removed.

local function triggerOrder()
    return Config.INSTANCE_ORDER or { "party", "raid", "scenario", "arena", "pvp" }
end

local function triggersActive(triggers)
    if type(triggers) ~= "table" then return false end
    for _, key in ipairs(triggerOrder()) do
        if triggers[key] then return true end
    end
    return false
end

-- Triggers table for a rule ("" = auto), or nil when there is no rule.
function Core.GetRule(name)
    local db = _G.CombatLogReminderDB
    if not db or type(db.rules) ~= "table" then return nil end
    local rule = db.rules[(type(name) == "string") and name or ""]
    if type(rule) ~= "table" then return nil end
    return rule
end

-- Set one trigger of a rule; creates the rule on demand, deletes it when all off.
-- Returns the triggers table, or nil when the rule was removed/never existed.
function Core.SetRuleTrigger(name, key, on)
    local db = _G.CombatLogReminderDB or Addon.EnsureDB()
    if type(db.rules) ~= "table" then db.rules = {} end
    name = (type(name) == "string") and name or ""
    if on then
        local rule = db.rules[name]
        if type(rule) ~= "table" then
            rule = {}
            db.rules[name] = rule
        end
        rule[key] = true
        return rule
    end
    local rule = db.rules[name]
    if type(rule) == "table" then
        rule[key] = false
        for _, k in ipairs(triggerOrder()) do
            if rule[k] then return rule end
        end
        db.rules[name] = nil
    end
    return nil
end

-- Ensure a rule exists (slash quick-add). New rules start with default triggers.
function Core.EnsureRule(name)
    local db = _G.CombatLogReminderDB or Addon.EnsureDB()
    if type(db.rules) ~= "table" then db.rules = {} end
    name = (type(name) == "string") and name or ""
    local rule = db.rules[name]
    if type(rule) ~= "table" then
        rule = {}
        for _, key in ipairs(triggerOrder()) do
            rule[key] = Config.INSTANCE_TYPES[key] and true or false
        end
        db.rules[name] = rule
    end
    return rule
end

-- All active rules in display order: auto first, then by macro list order.
-- Returns an array of { name, triggers }.
function Core.ListActiveRules()
    local list, seen = {}, {}
    local function consider(key)
        if seen[key] then return end
        seen[key] = true
        local triggers = Core.GetRule(key)
        if triggersActive(triggers) then
            list[#list + 1] = { name = key, triggers = triggers }
        end
    end
    consider("")
    for _, m in ipairs(Core.GetAllMacros()) do
        consider(m.name)
    end
    return list
end

-- Full macro list for the settings picker.
-- Returns an array of { index, name, icon, body, perCharacter }.
function Core.GetAllMacros()
    local macros = {}
    if type(_G.GetNumMacros) ~= "function" or type(_G.GetMacroInfo) ~= "function" then
        return macros
    end
    local ok, numGlobal, numPerChar = pcall(_G.GetNumMacros)
    if not ok then return macros end
    numGlobal = tonumber(numGlobal) or 0
    numPerChar = tonumber(numPerChar) or 0
    -- General macros 1..numGlobal; per-character macros 121..120+numPerChar.
    local ranges = { { 1, numGlobal, false }, { 121, 120 + numPerChar, true } }
    for _, range in ipairs(ranges) do
        for index = range[1], range[2] do
            local okInfo, name, icon, body = pcall(_G.GetMacroInfo, index)
            if okInfo and name and name ~= "" then
                macros[#macros + 1] = {
                    index = index, name = name, icon = icon,
                    body = body, perCharacter = range[3],
                }
            end
        end
    end
    return macros
end

-- Both matchers take (name, body): scan() passes both, extra args are ignored.
local function bodyMatches(name, body)
    if type(body) ~= "string" then return false end
    local lower = body:lower()
    for _, pattern in ipairs(Config.MACRO.autoPatterns) do
        if lower:find(pattern, 1, true) then return true end
    end
    return false
end

local function nameMatches(name)
    if type(name) ~= "string" or name == "" then return false end
    local lower = name:lower()
    for _, wanted in ipairs(Config.MACRO.autoNames) do
        if lower == wanted then return true end
    end
    return false
end

-- Pure auto-detect (no configured name): exact name match first, then body scan.
-- Returns index, name, icon, body -- or nil.
function Core.AutoDetectMacro()
    if type(_G.GetNumMacros) ~= "function" or type(_G.GetMacroInfo) ~= "function" then return nil end
    local okCount, numGlobal, numPerChar = pcall(_G.GetNumMacros)
    if not okCount then return nil end
    numGlobal = tonumber(numGlobal) or 0
    numPerChar = tonumber(numPerChar) or 0
    -- General macros 1..numGlobal; per-character macros start at slot 121.
    local ranges = { { 1, numGlobal }, { 121, 120 + numPerChar } }
    local function scan(matchFn)
        for _, range in ipairs(ranges) do
            for index = range[1], range[2] do
                local okInfo, name, icon, body = pcall(_G.GetMacroInfo, index)
                if okInfo and name and name ~= "" and matchFn(name, body) then
                    return index, name, icon, body
                end
            end
        end
        return nil
    end

    -- An exact name match (e.g. "LOG") wins over a body scan: the player named it on purpose.
    local index, name, icon, body = scan(nameMatches)
    if index then return index, name, icon, body end
    return scan(bodyMatches)
end

-- Resolve one rule to a live macro. "" = auto-detect, otherwise an exact name lookup.
-- Returns index, name, icon, body -- or nil (macro missing on this character).
function Core.ResolveRuleMacro(ruleName)
    ruleName = (type(ruleName) == "string") and ruleName or ""
    if ruleName == "" then return Core.AutoDetectMacro() end
    if type(_G.GetMacroIndexByName) ~= "function" or type(_G.GetMacroInfo) ~= "function" then
        return nil
    end
    local okIdx, index = pcall(_G.GetMacroIndexByName, ruleName)
    if not okIdx or not index or index == 0 then return nil end
    local okInfo, name, icon, body = pcall(_G.GetMacroInfo, index)
    if not okInfo or not name or name == "" then return nil end
    return index, name, icon, body
end

-- Rules matching an instance type, auto first then macro-list order, as live macros.
-- Returns an array of { key, index, name, icon }. Unresolvable rules are skipped
-- (e.g. a per-character macro on another character).
function Core.FindMatchingRules(instanceType)
    local found, seen = {}, {}
    if not instanceType then return found end
    local function consider(key)
        if seen[key] then return end
        seen[key] = true
        local rule = Core.GetRule(key)
        if type(rule) == "table" and rule[instanceType] then
            local index, name, icon = Core.ResolveRuleMacro(key)
            if index and name then
                found[#found + 1] = { key = key, index = index, name = name, icon = icon }
            end
        end
    end
    consider("")
    for _, m in ipairs(Core.GetAllMacros()) do
        consider(m.name)
    end
    return found
end

-- First active rule resolved to a live macro (for /clr test). Returns a match or nil.
function Core.GetFirstActiveMacro()
    for _, rule in ipairs(Core.ListActiveRules()) do
        local index, name, icon = Core.ResolveRuleMacro(rule.name)
        if index and name then
            return { key = rule.name, index = index, name = name, icon = icon }
        end
    end
    return nil
end

-- Action slots (1..180) that hold the given macro. Uses the documented GetActionInfo.
function Core.FindMacroActionSlots(macroIndex)
    local slots = {}
    if type(macroIndex) ~= "number" or type(_G.GetActionInfo) ~= "function" then return slots end
    for slot = 1, 180 do
        local ok, actionType, id = pcall(_G.GetActionInfo, slot)
        if ok and actionType == "macro" and id == macroIndex then
            slots[#slots + 1] = slot
        end
    end
    return slots
end

-- Returns instanceType, name, instanceID when the player is inside an instance,
-- otherwise nil. Trigger filtering is per-rule (see FindMatchingRules), not here.
function Core.GetCurrentInstance()
    if type(_G.IsInInstance) ~= "function" then return nil end
    local ok, isInstance, instanceType = pcall(_G.IsInInstance)
    if not ok or not isInstance then return nil end
    if not instanceType or instanceType == "" or instanceType == "none" then return nil end

    local name, instanceID
    if type(_G.GetInstanceInfo) == "function" then
        local ok2, iname, iType, diffID, diffName, maxPlayers, dynDiff, isDyn, iid =
            pcall(_G.GetInstanceInfo)
        if ok2 then
            name = iname
            instanceID = iid
        end
    end
    return instanceType, name, instanceID
end

-- Called on PLAYER_ENTERING_WORLD / ZONE_CHANGED_NEW_AREA / PLAYER_LOGIN.
-- Returns true when the player was warned.
function Core.OnEnterWorld()
    local instanceType, name, instanceID = Core.GetCurrentInstance()
    if not instanceType then
        Core._lastInstanceKey = nil -- left the instance: re-arm the warning
        return false
    end

    local key = instanceID or name or instanceType
    -- PLAYER_ENTERING_WORLD and ZONE_CHANGED_NEW_AREA can both fire on one transition,
    -- and /reload re-enters the same instance session.
    if key == Core._lastInstanceKey then return false end

    if not Core.IsCheckEnabled() then
        Core._lastInstanceKey = key
        return false
    end

    local matches = Core.FindMatchingRules(instanceType)
    if #matches == 0 then
        Core._lastInstanceKey = key
        return false
    end

    local enabled = Core.IsLoggingEnabled()
    if enabled == nil then
        -- Unknown (rate limited / API missing): never warn on a guess; retry on the next event.
        Addon.Log("WARN", "Core", "combat logging state unknown, skipping check")
        return false
    end

    Core._lastInstanceKey = key
    if enabled then return false end

    local now = (type(_G.GetTime) == "function") and _G.GetTime() or 0
    if now - Core._lastWarnAt < 10 then return false end
    Core._lastWarnAt = now

    -- One alert per entry: the first matching rule wins. The rest are only logged.
    if #matches > 1 then
        Addon.Log("INFO", "Core", "%d rules match %s, showing the first (%s)",
            #matches, tostring(instanceType), tostring(matches[1].name))
    end
    if Addon.UI then Addon.UI.ShowAlert(name or instanceType, matches[1]) end
    return true
end
