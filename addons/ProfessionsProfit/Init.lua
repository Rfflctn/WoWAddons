-- Init.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Namespace, version, saved variables, shared helpers.
-- VERSION must stay in sync with ## Version in the .toc and the newest CHANGELOG block.
-- WoW Lua 5.1: no goto, no //, no bitwise ops. No WoW calls at top level.

_G.ProfessionsProfit = _G.ProfessionsProfit or {}
local Addon = _G.ProfessionsProfit

Addon.NAME = "ProfessionsProfit"
Addon.VERSION = "0.1.0"
Addon.DB_SCHEMA = 1

-- pcall wrapper: first result or nil (never throws). Call sites use `local x = SafeCall(f)`.
function Addon.SafeCall(func, ...)
    if type(func) ~= "function" then return nil end
    local ok, result = pcall(func, ...)
    if ok then return result end
    return nil
end

function Addon.Log(level, fmt, ...)
    local message = fmt or ""
    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, fmt, ...)
        if ok then message = formatted end
    end
    print("|cff33ff99" .. Addon.NAME .. "|r [" .. tostring(level or "INFO") .. "] " .. tostring(message))
end

-- Create/repair the account-wide saved variables. Safe to call on every ADDON_LOADED.
function Addon.EnsureDB()
    if type(_G.ProfessionsProfitDB) ~= "table" then _G.ProfessionsProfitDB = {} end
    local db = _G.ProfessionsProfitDB
    if db.enabled == nil then db.enabled = true end
    if db.schemaVersion == nil or db.schemaVersion < Addon.DB_SCHEMA then
        db.schemaVersion = Addon.DB_SCHEMA
    end
    return db
end

function Addon.IsEnabled()
    local db = _G.ProfessionsProfitDB
    return not (type(db) == "table" and db.enabled == false)
end

function Addon.SetEnabled(enabled)
    local db = Addon.EnsureDB()
    db.enabled = enabled and true or false
    return db.enabled
end

-- Auctionator profit is a raw copper value in Forever (float, no rounding).
-- Display is integer copper; the value itself is not altered.
local function formatMoney(copper)
    local suffix = _G.ProfessionsProfitL10n and _G.ProfessionsProfitL10n.L or nil
    local money = copper
    if money < 0 then money = -money end
    money = math.floor(money)

    local gold = math.floor(money / 10000)
    local silver = math.floor((money % 10000) / 100)
    local copperLeft = money % 100

    local g = suffix and suffix.MONEY_G or "g"
    local s = suffix and suffix.MONEY_S or "s"
    local c = suffix and suffix.MONEY_C or "c"

    if gold > 0 then
        if silver > 0 then return gold .. g .. " " .. silver .. s end
        return gold .. g
    end
    if silver > 0 then
        if copperLeft > 0 then return silver .. s .. " " .. copperLeft .. c end
        return silver .. s
    end
    return copperLeft .. c
end

-- "+1г 20с" style text, "~" prefix when part of the prices is missing.
function Addon.FormatProfit(value, partial)
    local negative = value < 0
    local prefix
    if negative then
        prefix = partial and "~-" or "-"
    else
        prefix = partial and "~+" or "+"
    end
    return prefix .. formatMoney(value)
end

Addon.FormatMoney = formatMoney

_G.ProfessionsProfit = Addon
