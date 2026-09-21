-- Init.lua | CombatLogReminder | Retail 12.1.0
-- Addon namespace. Loads right after Locales.lua.
-- VERSION must stay in sync with ## Version in the .toc.
-- WoW Lua 5.1: no goto, no //, no bitwise ops. No WoW calls at top level.

_G.CombatLogReminder = _G.CombatLogReminder or {}
local Addon = _G.CombatLogReminder

Addon.NAME = "CombatLogReminder"
Addon.VERSION = "1.0.0"
Addon.DB_SCHEMA = 1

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
    if type(db.macroName) ~= "string" then db.macroName = "" end -- "" = auto-detect by body
    if db.schemaVersion == nil or db.schemaVersion < Addon.DB_SCHEMA then
        db.schemaVersion = Addon.DB_SCHEMA
    end
    return db
end

_G.CombatLogReminder = Addon
