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

-- Configured macro name ("" = auto-detect by body).
function Core.GetConfiguredMacroName()
    local db = _G.CombatLogReminderDB
    if db and type(db.macroName) == "string" and db.macroName ~= "" then return db.macroName end
    return nil
end

function Core.SetConfiguredMacroName(name)
    local db = _G.CombatLogReminderDB or Addon.EnsureDB()
    if type(name) ~= "string" or name == "" then
        db.macroName = ""
    else
        db.macroName = name
    end
    return db.macroName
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

-- Locate the player's combat-log macro. Returns index, name, icon, body -- or nil.
-- First by the configured name (GetMacroIndexByName), otherwise by scanning the macro
-- list for a combatlog-like body or one of the known macro names.
function Core.FindCombatLogMacro()
    local wanted = Core.GetConfiguredMacroName()
    if wanted then
        if type(_G.GetMacroIndexByName) ~= "function" or type(_G.GetMacroInfo) ~= "function" then
            return nil
        end
        local okIdx, index = pcall(_G.GetMacroIndexByName, wanted)
        if not okIdx or not index or index == 0 then return nil end
        local okInfo, name, icon, body = pcall(_G.GetMacroInfo, index)
        if not okInfo or not name or name == "" then return nil end
        return index, name, icon, body
    end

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

-- Returns instanceType, name, instanceID when the player is inside a watched instance,
-- otherwise nil. instanceType comes from IsInInstance(); name/instanceID from GetInstanceInfo().
function Core.GetCurrentInstance()
    if type(_G.IsInInstance) ~= "function" then return nil end
    local ok, isInstance, instanceType = pcall(_G.IsInInstance)
    if not ok or not isInstance then return nil end
    if not instanceType or instanceType == "" or instanceType == "none" then return nil end
    if not Config.INSTANCE_TYPES[instanceType] then return nil end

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

    if Addon.UI then Addon.UI.ShowAlert(name or instanceType) end
    return true
end
