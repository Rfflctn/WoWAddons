-- Init.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Namespace, version, saved variables, shared helpers.
-- VERSION must stay in sync with ## Version in the .toc and the newest CHANGELOG block.
-- WoW Lua 5.1: no goto, no //, no bitwise ops. No WoW calls at top level.

_G.ProfessionsProfit = _G.ProfessionsProfit or {}
local Addon = _G.ProfessionsProfit

Addon.NAME = "ProfessionsProfit"
Addon.VERSION = "0.5.0"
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
    if type(db.minProfit) ~= "number" or db.minProfit < 0 then db.minProfit = 0 end
    if type(db.minProfitBySkill) ~= "table" then db.minProfitBySkill = {} end
    if db.showOnAuctionTooltip == nil then
        local config = Addon.Config
        db.showOnAuctionTooltip = not (type(config) == "table" and config.AH_TOOLTIP_DEFAULT == false)
    end
    if db.showProfitableSection == nil then
        local config = Addon.Config
        db.showProfitableSection = not (type(config) == "table" and config.ADV_SECTION_DEFAULT == false)
    end
    if db.schemaVersion == nil or db.schemaVersion < Addon.DB_SCHEMA then
        db.schemaVersion = Addon.DB_SCHEMA
    end
    return db
end

-- Active profession key (Cooking, Blacksmithing, ...). Used to keep a separate
-- minimum-profit filter per profession. On this client the crafting page exposes
-- nothing, but C_TradeSkillUI.GetBaseProfessionInfo() returns professionID
-- (164 = Blacksmithing, 185 = Cooking), which is stable per profession.
function Addon.GetActiveSkillLineID()
    local id

    local page = _G.ProfessionsFrame and _G.ProfessionsFrame.CraftingPage
    if type(page) == "table" then
        id = page.skillLineID
        if type(id) ~= "number" and type(page.GetSkillLineID) == "function" then
            id = Addon.SafeCall(page.GetSkillLineID, page)
        end
        if type(id) ~= "number" and type(page.GetProfessionInfo) == "function" then
            local info = Addon.SafeCall(page.GetProfessionInfo, page)
            if type(info) == "table" then
                id = info.skillLineID or info.skillLineId or info.skillLine
            end
        end
    end

    if type(id) ~= "number" and type(_G.C_TradeSkillUI) == "table"
        and type(C_TradeSkillUI.GetBaseProfessionInfo) == "function" then
        local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
        if ok and type(info) == "table" then
            id = info.skillLineID or info.professionID or info.skillLineId
        end
    end

    return type(id) == "number" and id or nil
end

-- Minimum profit to show, in copper. Per profession when the skill line is known,
-- otherwise the global value. 0 means "no threshold": every priced recipe is
-- visible, including loss-making ones (handy to pick the least bad way to level).
function Addon.GetMinProfit()
    local db = _G.ProfessionsProfitDB
    local skillLineID = Addon.GetActiveSkillLineID()
    if skillLineID and type(db) == "table" and type(db.minProfitBySkill) == "table" then
        local value = db.minProfitBySkill[skillLineID]
        if type(value) == "number" and value >= 0 then return value end
    end

    local value = type(db) == "table" and db.minProfit or nil
    if type(value) ~= "number" or value < 0 then return 0 end
    return value
end

function Addon.SetMinProfit(copper)
    local db = Addon.EnsureDB()
    copper = tonumber(copper) or 0
    if copper < 0 then copper = 0 end
    copper = math.floor(copper)

    local skillLineID = Addon.GetActiveSkillLineID()
    if skillLineID then
        db.minProfitBySkill = db.minProfitBySkill or {}
        db.minProfitBySkill[skillLineID] = copper
    else
        db.minProfit = copper
    end
    return copper
end

-- Row visibility for the recipe list: a zero (or empty) filter shows everything,
-- negatives included; a positive filter keeps values at or above the threshold.
-- The "Profitable" section does not use this helper: it never lists losses.
function Addon.PassesProfitFilter(value, minProfit)
    if type(value) ~= "number" then return false end
    if type(minProfit) ~= "number" then minProfit = Addon.GetMinProfit() end
    if minProfit <= 0 then return true end
    return value >= minProfit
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

-- Auction house tooltip (profit of what a recipe item teaches). Stored separately
-- from the recipe-list switch: users often want one without the other.
function Addon.IsAuctionTooltipEnabled()
    local db = _G.ProfessionsProfitDB
    return not (type(db) == "table" and db.showOnAuctionTooltip == false)
end

function Addon.SetAuctionTooltipEnabled(enabled)
    local db = Addon.EnsureDB()
    db.showOnAuctionTooltip = enabled and true or false
    return db.showOnAuctionTooltip
end

-- "Profitable" section above the recipe categories. Independent from both other
-- switches; it only affects the profession recipe list.
function Addon.IsAdvEnabled()
    local db = _G.ProfessionsProfitDB
    return not (type(db) == "table" and db.showProfitableSection == false)
end

function Addon.SetAdvEnabled(enabled)
    local db = Addon.EnsureDB()
    db.showProfitableSection = enabled and true or false
    return db.showProfitableSection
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
