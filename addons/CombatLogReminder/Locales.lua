-- Locales.lua | CombatLogReminder | Retail 12.1.0
-- All addon strings. Locales: enUS (base), ruRU. Missing keys fall back to enUS.
-- Usage: L["KEY"] -- string; TL("KEY", ...) -- string.format.

CombatLogReminderLocale = {
    enUS = {
        ALERT_TITLE = "Combat log is disabled",
        ALERT_BODY = "You entered %s, but combat logging (/combatlog) is off.",
        ALERT_HINT = "Press the button (your macro) to start logging, or type /combatlog.",

        BTN_ENABLE = "Enable",
        BTN_DISMISS = "Dismiss",
        BTN_RUN_MACRO = "Run: %s",
        TIP_RUN_MACRO = "Runs your own macro (button click), not an addon command.",

        ST_ENABLED = "Combat logging enabled.",
        ST_ENABLE_FAILED = "Could not enable combat logging (rate limited). Try again in ~10 s.",
        ST_LOGGING_ON = "Combat logging: ON",
        ST_LOGGING_OFF = "Combat logging: OFF",
        ST_UNKNOWN = "Combat logging: unknown (rate limited)",
        ST_CHECK_ON = "Dungeon check: ON",
        ST_CHECK_OFF = "Dungeon check: OFF",
        ST_SOUND_ON = "Alert sound: ON",
        ST_SOUND_OFF = "Alert sound: OFF",
        ST_HIGHLIGHT_ON = "Action bar highlight: ON",
        ST_HIGHLIGHT_OFF = "Action bar highlight: OFF",
        ST_RULE_SET = "Rule: %s [%s]",
        ST_RULES_NONE = "No active rules. Use /clr config or /clr macro <name>.",
        ST_MACRO_USAGE = "Usage: /clr macro - list rules | /clr macro <name> - add rule | /clr macro auto - show auto rule",
        ST_TEST = "Test alert shown.",

        TEST_INSTANCE = "Test Dungeon",

        CFG_TITLE = "CombatLogReminder — Settings",
        CFG_TRIGGER = "Remind when entering",
        CFG_MACRO = "Macro to remind about",
        CFG_OTHER = "Other",
        CFG_MACRO_AUTO = "Auto (by body/name)",
        CFG_TAG_CHAR = "(char)",
        CFG_SOUND = "Alert sound",
        CFG_HIGHLIGHT = "Action button highlight",

        TRIGGER_PARTY = "Dungeon (party)",
        TRIGGER_RAID = "Raid",
        TRIGGER_SCENARIO = "Scenario",
        TRIGGER_ARENA = "Arena",
        TRIGGER_PVP = "Battleground",

        TR_SHORT_PARTY = "D",
        TR_SHORT_RAID = "R",
        TR_SHORT_SCENARIO = "Sc",
        TR_SHORT_ARENA = "A",
        TR_SHORT_PVP = "BG",

        BTN_TEST = "Test",
        BTN_CLOSE = "Close",

        PRINT_HELP = "Commands: /clr status | /clr config - settings | /clr on|off - dungeon check | /clr sound on|off | /clr highlight on|off | /clr macro <name>|auto | /clr enable - turn combat log on | /clr test - show test alert | /clr help",
    },
    ruRU = {
        ALERT_TITLE = "Журнал боя выключен",
        ALERT_BODY = "Вы вошли в %s, но журнал боя (/combatlog) выключен.",
        ALERT_HINT = "Нажмите кнопку (ваш макрос), чтобы начать запись, или введите /combatlog.",

        BTN_ENABLE = "Включить",
        BTN_DISMISS = "Закрыть",
        BTN_RUN_MACRO = "Запустить: %s",
        TIP_RUN_MACRO = "Запускает именно твой макрос (нажатием), а не команду аддона.",

        ST_ENABLED = "Журнал боя включён.",
        ST_ENABLE_FAILED = "Не удалось включить журнал боя (ограничение частоты). Повторите через ~10 с.",
        ST_LOGGING_ON = "Журнал боя: ВКЛ",
        ST_LOGGING_OFF = "Журнал боя: ВЫКЛ",
        ST_UNKNOWN = "Журнал боя: неизвестно (ограничение частоты)",
        ST_CHECK_ON = "Проверка при входе в подземелье: ВКЛ",
        ST_CHECK_OFF = "Проверка при входе в подземелье: ВЫКЛ",
        ST_SOUND_ON = "Звук уведомления: ВКЛ",
        ST_SOUND_OFF = "Звук уведомления: ВЫКЛ",
        ST_HIGHLIGHT_ON = "Подсветка кнопки на панели: ВКЛ",
        ST_HIGHLIGHT_OFF = "Подсветка кнопки на панели: ВЫКЛ",
        ST_RULE_SET = "Правило: %s [%s]",
        ST_RULES_NONE = "Нет активных правил. Используй /clr config или /clr macro <имя>.",
        ST_MACRO_USAGE = "Использование: /clr macro — список правил | /clr macro <имя> — добавить правило | /clr macro auto — показать авто-правило",
        ST_TEST = "Тестовое уведомление показано.",

        TEST_INSTANCE = "Тестовое подземелье",

        CFG_TITLE = "CombatLogReminder — настройки",
        CFG_TRIGGER = "Напоминать при входе в",
        CFG_MACRO = "Макрос, о котором напоминать",
        CFG_OTHER = "Прочее",
        CFG_MACRO_AUTO = "Авто (по телу/имени)",
        CFG_TAG_CHAR = "(перс.)",
        CFG_SOUND = "Звук уведомления",
        CFG_HIGHLIGHT = "Подсветка кнопки на панели",

        TRIGGER_PARTY = "Подземелье (группа)",
        TRIGGER_RAID = "Рейд",
        TRIGGER_SCENARIO = "Сценарий",
        TRIGGER_ARENA = "Арена",
        TRIGGER_PVP = "Поле боя",

        TR_SHORT_PARTY = "П",
        TR_SHORT_RAID = "Р",
        TR_SHORT_SCENARIO = "С",
        TR_SHORT_ARENA = "А",
        TR_SHORT_PVP = "ПБ",

        BTN_TEST = "Проверить",
        BTN_CLOSE = "Закрыть",

        PRINT_HELP = "Команды: /clr status | /clr config — настройки | /clr on|off — проверка при входе | /clr sound on|off | /clr highlight on|off | /clr macro <имя>|auto | /clr enable — включить журнал боя | /clr test — тестовое уведомление | /clr help",
    },
}

local CombatLogReminderL10n = { locales = CombatLogReminderLocale }
local active = "enUS"

local function resolve(key)
    local t = CombatLogReminderLocale[active]
    local s = t and t[key]
    if s == nil then s = CombatLogReminderLocale.enUS[key] end
    if s == nil then return key end
    return s
end

CombatLogReminderL10n.L = setmetatable({}, { __index = function(_, key) return resolve(key) end })

function CombatLogReminderL10n.TL(key, ...)
    local s = resolve(key)
    if select("#", ...) > 0 then return string.format(s, ...) end
    return s
end

function CombatLogReminderL10n.GetLocale() return active end

function CombatLogReminderL10n.SetLocale(code)
    if code and CombatLogReminderLocale[code] then active = code end
    return active
end

function CombatLogReminderL10n.DetectLocale()
    local rl = (_G.GetLocale and GetLocale()) or "enUS"
    if rl:find("^ru") then return "ruRU" end
    return "enUS"
end

_G.CombatLogReminderL10n = CombatLogReminderL10n
