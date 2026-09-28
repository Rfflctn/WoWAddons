-- Init.lua | CombatLogReminder | Retail 12.1.0
-- Addon namespace. Loads right after Locales.lua.
-- VERSION must stay in sync with ## Version in the .toc.
-- WoW Lua 5.1: no goto, no //, no bitwise ops. No WoW calls at top level.

_G.CombatLogReminder = _G.CombatLogReminder or {}
local Addon = _G.CombatLogReminder

Addon.NAME = "CombatLogReminder"
Addon.VERSION = "1.0.0"
Addon.DB_SCHEMA = 2

-- pcall wrapper: first result or nil (never throws). Call sites use `local x = SafeCall(f)`.
function Addon.SafeCall(func, ...)
    if type(func) ~= "function" then return nil end
    local ok, result = pcall(func, ...)
    if ok then return result end
    return nil
end

function Addon.Log(level, module, fmt, ...)
    local msg = fmt or ""
    if select("#", ...) > 0 then
        local ok, s = pcall(string.format, fmt, ...)
        if ok then msg = s end
    end
    print("|cff33ff99" .. tostring(Addon.NAME) .. "|r [" .. tostring(level or "INFO") .. "] " .. tostring(msg))
end

-- Create/repair the account-wide saved variables. Safe to call on every ADDON_LOADED.
function Addon.EnsureDB()
    if type(_G.CombatLogReminderDB) ~= "table" then _G.CombatLogReminderDB = {} end
    local db = _G.CombatLogReminderDB
    if db.enabled == nil then db.enabled = true end -- run the dungeon-entry check
    if db.sound == nil then db.sound = true end -- play a sound with the alert
    if db.highlight == nil then db.highlight = true end -- glow the macro's action button
    -- Rules: macro name -> its own trigger set ("" = auto-detect rule).
    if type(db.rules) ~= "table" then db.rules = {} end
    local cfg = _G.CombatLogReminderConfig
    local order = (cfg and cfg.INSTANCE_ORDER)
        or { "party", "raid", "scenario", "arena", "pvp" }
    local defaults = (cfg and cfg.INSTANCE_TYPES) or {}
    local schema = tonumber(db.schemaVersion) or 0
    if schema < 2 then
        -- Schema 1 -> 2: one macro (db.macroName) + one global trigger set
        -- becomes one rule. Fresh installs get an Auto rule with defaults.
        if type(db.triggers) == "table"
                or (type(db.macroName) == "string" and db.macroName ~= "") then
            local oldName = (type(db.macroName) == "string") and db.macroName or ""
            local src = (type(db.triggers) == "table") and db.triggers or defaults
            local rule = {}
            for _, key in ipairs(order) do
                rule[key] = src[key] and true or false
            end
            db.rules[oldName] = rule
        elseif next(db.rules) == nil then
            local rule = {}
            for _, key in ipairs(order) do
                rule[key] = defaults[key] and true or false
            end
            db.rules[""] = rule
        end
        db.macroName = nil
        db.triggers = nil
        db.schemaVersion = 2
    end
    -- Repair: drop malformed rules, fill missing trigger keys.
    for name, rule in pairs(db.rules) do
        if type(rule) ~= "table" then
            db.rules[name] = nil
        else
            for _, key in ipairs(order) do
                if rule[key] == nil then rule[key] = false end
            end
        end
    end
    return db
end

_G.CombatLogReminder = Addon
