-- Config.lua | CombatLogReminder | Retail 12.1.0
-- Instance filter and UI constants. Data lives in the saved variable CombatLogReminderDB.

CombatLogReminderConfig = CombatLogReminderConfig or {}

-- Instance types that trigger the check. Values match the second return of IsInInstance().
-- party = dungeon, raid = raid, scenario = scenario/delve-like content.
-- arena/pvp are off by default (not "подземелья").
CombatLogReminderConfig.INSTANCE_TYPES = {
    party = true,
    raid = true,
    scenario = true,
    arena = false,
    pvp = false,
}

-- Display/migration order for the trigger keys above.
CombatLogReminderConfig.INSTANCE_ORDER = { "party", "raid", "scenario", "arena", "pvp" }

CombatLogReminderConfig.UI = {
    WIDTH = 460,
    HEIGHT = 340,
    CENTER_X = 0, -- alert anchor: middle of the screen
    CENTER_Y = 100,
    MACRO_SIZE = 116, -- square button; the icon inside is exactly 100x100 (8px inset)
    BUTTON_WIDTH = 170,
    ALERT_SECONDS = 20, -- auto-hide delay
}

CombatLogReminderConfig.SETTINGS = {
    WIDTH = 400,
    HEIGHT = 500,
    ROW_H = 26, -- macro picker row height
    LIST_H = 170, -- macro picker list height
}

-- The player's own combat-log macro. When the saved macroName (DB) is empty the addon
-- looks for the first macro whose body contains one of autoPatterns (lowercased, plain)
-- or whose name exactly matches one of autoNames (lowercased).
CombatLogReminderConfig.MACRO = {
    autoPatterns = { "combatlog", "combat log", "журналбоя", "журнал боя" },
    autoNames = { "log", "combatlog", "combat log", "журналбоя", "журнал боя" },
}

-- Best-effort highlight of the macro's button on the (standard) action bars.
-- Custom action bar addons (Bartender/ElvUI/Dominos) replace these frames; if no
-- button is found the highlight is skipped and the alert button is still used.
CombatLogReminderConfig.HIGHLIGHT = {
    buttonBases = {
        "ActionButton",
        "MultiBarBottomLeftButton",
        "MultiBarBottomRightButton",
        "MultiBarLeftButton",
        "MultiBarRightButton",
        "MultiBar5Button",
        "MultiBar6Button",
        "MultiBar7Button",
    },
    buttonsPerBar = 12,
    GLOW_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border",
    GLOW_COLOR = { 1.00, 0.82, 0.00 },
    PADDING = 6,
}

CombatLogReminderConfig.SOUND = {
    -- SOUNDKIT.RAID_WARNING; a numeric fallback keeps this working if the table moves.
    RAID_WARNING = 8959,
}

CombatLogReminderConfig.COLORS = {
    TITLE  = { 1.00, 0.35, 0.35 },
    HEADER = { 1.00, 0.82, 0.00 },
    TEXT   = { 1.00, 1.00, 1.00 },
    HINT   = { 0.85, 0.85, 0.85 },
    OK     = { 0.20, 0.90, 0.30 },
    ERR    = { 1.00, 0.35, 0.35 },
}
