-- Locales.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Locales: enUS (base), ruRU. Chosen by GetLocale(); missing keys fall back to enUS.
-- Usage: L.KEY -- string; TL("KEY", ...) -- string.format.

ProfessionsProfitLocale = {
    enUS = {
        MONEY_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t",
        MONEY_S = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t",
        MONEY_C = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t",

        CMD_ON = "Profit display enabled.",
        CMD_OFF = "Profit display disabled.",
        CMD_AH_ON = "Item tooltip profit enabled.",
        CMD_AH_OFF = "Item tooltip profit disabled.",
        CMD_HELP = "Commands: /pp on|off - toggle recipe list | /pp ah on|off - toggle item tooltip | /pp adv on|off|build - profitable section | /pp min <gold> - minimum profit | /pp debug - diagnostics | /pp explore - recipe list internals | /pp header - profession window header frames | /pp help",
        CMD_STATUS = "Display: %s",
        CMD_MIN = "Minimum profit: %s gold.",

        TT_PROFIT = "Profit",
        TT_COST = "Craft cost",

        ADV_SECTION = "Profitable",
        ADV_CHECK_TIP = "Show or hide the \"Profitable\" group above the recipe categories. Same as /pp adv on|off.",
        CMD_ADV_ON = "Profitable section enabled.",
        CMD_ADV_OFF = "Profitable section disabled.",
        TT_VALUE = "Value",

        FILTER_TITLE = "Minimum profit",
        FILTER_TIP = "Rows with profit below this value are hidden. In gold, decimals allowed (0.5 = 50s). Empty or 0 - show all recipes, including loss-making ones (negative profit is shown in red). The \"Profitable\" section still lists only non-negative recipes. Each profession has its own value.",

        DIAG_TITLE = "Diagnostics:",
        DIAG_AUCTIONATOR = "Auctionator: %s",
        DIAG_DB = "Price database: %s",
        DIAG_RECIPE_LIST = "Recipe list hook: %s",
        DIAG_AH_TOOLTIP = "Item tooltip hook: %s",
        DIAG_RECIPE_MAP = "Recipe map entries: %d",
        DIAG_TOOLTIP_LOG = "Tooltip, last items:",
        DIAG_TOOLTIP_EMPTY = "none yet",
        DIAG_TOOLTIP_ITEM = "item %s, spell %s: %s",
        DIAG_TOOLTIP_OK = "profit %s",
        DIAG_ADV = "Profitable section: %s",
        DIAG_ADV_RESULT = "Profitable section rebuild: %s (%s)",
        DIAG_ADV_STATS = "Section rebuilds: %s, list updates: full %s / flush %s / provider %s",
        DIAG_ROWS = "Visible rows updated: %d",
        DIAG_VERSION = "Version: %s",

        DIAG_SELECTED = "Selected recipe: %s (recipeID %d)",
        DIAG_OUTPUT = "Output item: %s",
        DIAG_OUTPUT_PRICE = "Output price (AH): %s",
        DIAG_VALUE = "Output value after the AH cut: %s",
        DIAG_COST = "Craft cost (Auctionator): %s",
        DIAG_PROFIT = "Auctionator profit: %s",
        DIAG_UNPRICED = "Reagents with no price: %s",
        DIAG_NONE_SELECTED = "No recipe selected in the profession window.",
        DIAG_ROW_HIDDEN = "Row is empty because: %s",

        ST_ON = "on",
        ST_OFF = "off",
        ST_YES = "yes",
        ST_NOT_READY = "not ready",
        ST_NOT_HOOKED = "not hooked",

        REASON_AUCTIONATOR = "addon not loaded (install Auctionator)",
        REASON_API = "Auctionator API v1 is missing",
        REASON_PRICE = "Auctionator API GetAuctionPriceByItemID is missing",
        REASON_DB = "Auctionator price database is not ready yet",
        REASON_CRAFTING = "Auctionator crafting calculator is missing",
        REASON_CONSTANTS = "Auctionator constants are missing",
        REASON_MIXIN = "Blizzard recipe list mixin is not loaded yet",
        REASON_RECIPE_INFO = "Blizzard returned no recipe info",
        REASON_SCHEMATIC = "Blizzard returned no recipe schematic",
        REASON_OUTPUT_LINK = "Blizzard returned no output item link",
        REASON_OUTPUT_PRICE = "no auction price in Auctionator for the output item",
        REASON_CALC = "calculation failed",
        REASON_ERROR = "unexpected error",
        REASON_NEGATIVE = "profit is below the minimum-profit filter",
        REASON_NO_RECIPE_DATA = "no recipe data for this item",
    },
    ruRU = {
        MONEY_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t",
        MONEY_S = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t",
        MONEY_C = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t",

        CMD_ON = "Показ прибыли включён.",
        CMD_OFF = "Показ прибыли выключен.",
        CMD_AH_ON = "Прибыль в тултипе предмета включена.",
        CMD_AH_OFF = "Прибыль в тултипе предмета выключена.",
        CMD_HELP = "Команды: /pp on|off — список рецептов | /pp ah on|off — тултип предмета | /pp adv on|off|build — раздел «Выгодное» | /pp min <золото> — минимальная прибыль | /pp debug — диагностика | /pp explore — внутренности списка рецептов | /pp header — фреймы шапки окна профессии | /pp help",
        CMD_STATUS = "Показ: %s",
        CMD_MIN = "Минимальная прибыль: %s золота.",

        TT_PROFIT = "Доход",
        TT_COST = "Себестоимость",

        ADV_SECTION = "Выгодное",
        ADV_CHECK_TIP = "Показывать или скрывать раздел «Выгодное» над категориями рецептов. То же самое, что /pp adv on|off.",
        CMD_ADV_ON = "Раздел «Выгодное» включён.",
        CMD_ADV_OFF = "Раздел «Выгодное» выключен.",
        TT_VALUE = "Стоимость",

        FILTER_TITLE = "Минимальная прибыль",
        FILTER_TIP = "Строки с прибылью ниже этого значения не показываются. В золоте, можно с дробью (0.5 = 50с). Пусто или 0 — показывать все рецепты, включая убыточные (отрицательная прибыль выделена красным). В раздел «Выгодное» убыточные не попадают. У каждой профессии своё значение.",

        DIAG_TITLE = "Диагностика:",
        DIAG_AUCTIONATOR = "Auctionator: %s",
        DIAG_DB = "База цен: %s",
        DIAG_RECIPE_LIST = "Хук списка рецептов: %s",
        DIAG_AH_TOOLTIP = "Хук тултипа предмета: %s",
        DIAG_RECIPE_MAP = "Записей в карте рецептов: %d",
        DIAG_TOOLTIP_LOG = "Тултип, последние предметы:",
        DIAG_TOOLTIP_EMPTY = "пока нет",
        DIAG_TOOLTIP_ITEM = "предмет %s, спелл %s: %s",
        DIAG_TOOLTIP_OK = "доход %s",
        DIAG_ADV = "Раздел «Выгодное»: %s",
        DIAG_ADV_RESULT = "Пересборка «Выгодного»: %s (%s)",
        DIAG_ADV_STATS = "Пересборок: %s, обновлений списка: full %s / flush %s / provider %s",
        DIAG_ROWS = "Обновлено видимых строк: %d",
        DIAG_VERSION = "Версия: %s",

        DIAG_SELECTED = "Выбранный рецепт: %s (recipeID %d)",
        DIAG_OUTPUT = "Предмет-результат: %s",
        DIAG_OUTPUT_PRICE = "Цена результата (АХ): %s",
        DIAG_VALUE = "Стоимость после комиссии АХ: %s",
        DIAG_COST = "Себестоимость (Auctionator): %s",
        DIAG_PROFIT = "Доход (Auctionator): %s",
        DIAG_UNPRICED = "Реагенты без цены: %s",
        DIAG_NONE_SELECTED = "В окне профессии рецепт не выбран.",
        DIAG_ROW_HIDDEN = "Строка пустая, потому что: %s",

        ST_ON = "вкл",
        ST_OFF = "выкл",
        ST_YES = "да",
        ST_NOT_READY = "не готова",
        ST_NOT_HOOKED = "не подключён",

        REASON_AUCTIONATOR = "аддон не загружен (установите Auctionator)",
        REASON_API = "нет API v1 Auctionator",
        REASON_PRICE = "нет Auctionator.API.v1.GetAuctionPriceByItemID",
        REASON_DB = "база цен Auctionator ещё не готова",
        REASON_CRAFTING = "нет калькулятора крафта Auctionator",
        REASON_CONSTANTS = "нет констант Auctionator",
        REASON_MIXIN = "миксин списка рецептов Blizzard ещё не загружен",
        REASON_RECIPE_INFO = "Blizzard не отдал данные рецепта",
        REASON_SCHEMATIC = "Blizzard не отдал схему рецепта",
        REASON_OUTPUT_LINK = "Blizzard не отдал ссылку на предмет-результат",
        REASON_OUTPUT_PRICE = "в Auctionator нет аукционной цены на предмет-результат",
        REASON_CALC = "расчёт не удался",
        REASON_ERROR = "непредвиденная ошибка",
        REASON_NEGATIVE = "доход ниже фильтра минимальной прибыли",
        REASON_NO_RECIPE_DATA = "для этого предмета нет данных рецепта",
    },
}

ProfessionsProfitL10n = {}

local active = "enUS"

local function resolve(key)
    local table_ = ProfessionsProfitLocale[active]
    local value = table_ and table_[key]
    if value == nil then
        value = ProfessionsProfitLocale.enUS[key]
    end
    if value == nil then
        return tostring(key)
    end
    return value
end

ProfessionsProfitL10n.L = setmetatable({}, { __index = function(_, key) return resolve(key) end })

function ProfessionsProfitL10n.TL(key, ...)
    local s = resolve(key)
    if select("#", ...) > 0 then return string.format(s, ...) end
    return s
end

function ProfessionsProfitL10n.GetLocale() return active end

function ProfessionsProfitL10n.SetLocale(code)
    if code and ProfessionsProfitLocale[code] then active = code end
    return active
end

function ProfessionsProfitL10n.DetectLocale()
    local locale = (_G.GetLocale and GetLocale()) or "enUS"
    if locale:find("^ru") then return "ruRU" end
    return "enUS"
end

_G.ProfessionsProfitL10n = ProfessionsProfitL10n
