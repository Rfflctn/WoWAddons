-- Commands.lua | CombatLogReminder | Retail 12.1.0
-- Slash commands and client events. No game logic here (see Core.lua).

local Addon = _G.CombatLogReminder
local L10n = _G.CombatLogReminderL10n
local L = L10n.L
local TL = L10n.TL
local Core = Addon.Core
local UI = Addon.UI

local function say(text)
    print("|cff33ff99" .. Addon.NAME .. "|r: " .. text)
end

local function stateText()
    local enabled = Core.IsLoggingEnabled()
    if enabled == nil then return L.ST_UNKNOWN end
    if enabled then return L.ST_LOGGING_ON end
    return L.ST_LOGGING_OFF
end

local function printRules()
    local rules = Core.ListActiveRules()
    if #rules == 0 then
        say(L.ST_RULES_NONE)
    else
        for _, rule in ipairs(rules) do
            say(TL("ST_RULE_SET", UI.RuleDisplayName(rule.name), UI.RuleSummary(rule.name)))
        end
    end
    say(L.ST_MACRO_USAGE)
end

local function printStatus()
    print("|cff33ff99" .. Addon.NAME .. "|r " .. Addon.VERSION)
    print("  " .. stateText())
    print("  " .. (Core.IsCheckEnabled() and L.ST_CHECK_ON or L.ST_CHECK_OFF))
    print("  " .. (Core.IsSoundEnabled() and L.ST_SOUND_ON or L.ST_SOUND_OFF))
    print("  " .. (Core.IsHighlightEnabled() and L.ST_HIGHLIGHT_ON or L.ST_HIGHLIGHT_OFF))
end

local function registerSlash()
    SLASH_COMBATLOGREMINDER1 = "/clr"
    SLASH_COMBATLOGREMINDER2 = "/combatlogreminder"
    SlashCmdList["COMBATLOGREMINDER"] = function(raw)
        -- Keep the original case for macro names (they are case-sensitive).
        local msg = (raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local lower = msg:lower()

        if msg == "" or lower == "status" then
            printStatus()
        elseif lower == "on" then
            Core.SetCheckEnabled(true)
            say(L.ST_CHECK_ON)
        elseif lower == "off" then
            Core.SetCheckEnabled(false)
            say(L.ST_CHECK_OFF)
        elseif lower == "sound on" then
            Core.SetSoundEnabled(true)
            say(L.ST_SOUND_ON)
        elseif lower == "sound off" then
            Core.SetSoundEnabled(false)
            say(L.ST_SOUND_OFF)
        elseif lower == "highlight on" then
            Core.SetHighlightEnabled(true)
            say(L.ST_HIGHLIGHT_ON)
        elseif lower == "highlight off" then
            Core.SetHighlightEnabled(false)
            say(L.ST_HIGHLIGHT_OFF)
        elseif lower == "enable" then
            if Core.EnableLogging() then
                say(L.ST_ENABLED)
            else
                say(L.ST_ENABLE_FAILED)
            end
        elseif lower == "test" then
            UI.ShowAlert(L.TEST_INSTANCE, Core.GetFirstActiveMacro())
            say(L.ST_TEST)
        elseif lower == "config" or lower == "options" or lower == "settings" then
            UI.ToggleConfig()
        elseif lower == "macro" then
            printRules()
        elseif lower:match("^macro%s") then
            local name = msg:match("^%a+%s+(.*)$") or ""
            name = name:gsub("^%s+", ""):gsub("%s+$", "")
            if name:lower() == "auto" then
                local rule = Core.GetRule("")
                if rule then
                    say(TL("ST_RULE_SET", UI.RuleDisplayName(""), UI.RuleSummary("")))
                else
                    say(L.ST_RULES_NONE)
                end
                say(L.ST_MACRO_USAGE)
            elseif name == "" then
                printRules()
            else
                -- Quick-add: a new rule starts with the default trigger set.
                Core.EnsureRule(name)
                say(TL("ST_RULE_SET", UI.RuleDisplayName(name), UI.RuleSummary(name)))
            end
        else
            say(L.PRINT_HELP)
        end
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:RegisterEvent("UPDATE_MACROS")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= Addon.NAME then return end
        Addon.EnsureDB()
        L10n.SetLocale(L10n.DetectLocale())
    elseif event == "PLAYER_LOGIN" then
        Addon.EnsureDB()
        Core.OnEnterWorld()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        Core.OnEnterWorld()
    elseif event == "UPDATE_MACROS" then
        -- The addon never edits macros itself, so this is always an external change.
        if UI._config and UI._config:IsShown() then UI.RefreshConfig() end
    end
end)

registerSlash()
