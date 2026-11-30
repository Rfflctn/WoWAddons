-- Commands.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Slash commands and client events. No profit logic here (see Core.lua / UI.lua).

local Addon = _G.ProfessionsProfit
local L10n = _G.ProfessionsProfitL10n
local L = L10n.L
local Core = Addon.Core
local UI = Addon.UI

local function statusText(enabled)
    return enabled and L.ST_ON or L.ST_OFF
end

local function printStatus()
    Addon.Log("INFO", L.CMD_STATUS, statusText(Addon.IsEnabled()))
    Addon.Log("INFO", L.DIAG_AH_TOOLTIP, statusText(Addon.IsAuctionTooltipEnabled()))
    Addon.Log("INFO", L.DIAG_ADV, statusText(Addon.IsAdvEnabled()))
end

local function recipeMapSize()
    local recipes = _G.ProfessionsProfitRecipes
    if type(recipes) ~= "table" then return 0 end
    local count = 0
    for _ in pairs(recipes) do count = count + 1 end
    return count
end

local function itemName(itemID)
    if type(itemID) ~= "number" then return "?" end
    local getItemInfo = (_G.C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    local name = type(getItemInfo) == "function" and getItemInfo(itemID) or nil
    return string.format("%s (#%d)", tostring(name or "?"), itemID)
end

local function selectedRecipeInfo()
    local frame = _G.ProfessionsFrame
    local page = frame and frame.CraftingPage
    local form = page and page.SchematicForm
    if type(form) ~= "table" then return nil end
    local getInfo = form.GetRecipeInfo
    if type(getInfo) ~= "function" then return nil end
    return Addon.SafeCall(getInfo, form)
end

-- Explains a single recipe: why a row can be empty and what Auctionator returns.
local function printSelectedRecipe()
    local info = selectedRecipeInfo()
    if type(info) ~= "table" or type(info.recipeID) ~= "number" then
        Addon.Log("INFO", L.DIAG_NONE_SELECTED)
        return
    end

    Addon.Log("INFO", L.DIAG_SELECTED, tostring(info.name or "?"), info.recipeID)
    local details, reason = Core.ComputeProfit(info.recipeID)
    if not details then
        Addon.Log("INFO", L.DIAG_ROW_HIDDEN, L10n.TL(reason or "REASON_ERROR"))
        return
    end

    Addon.Log("INFO", L.DIAG_OUTPUT, details.outputLink or itemName(details.outputItemID))
    Addon.Log("INFO", L.DIAG_OUTPUT_PRICE, Addon.FormatMoney(details.outputPrice))
    Addon.Log("INFO", L.DIAG_VALUE, Addon.FormatMoney(details.saleValue))
    Addon.Log("INFO", L.DIAG_COST, Addon.FormatMoney(details.cost))
    Addon.Log("INFO", L.DIAG_PROFIT, Addon.FormatProfit(details.value, details.partial))
    if #details.unpriced > 0 then
        local parts = {}
        for _, itemID in ipairs(details.unpriced) do
            table.insert(parts, itemName(itemID))
        end
        Addon.Log("INFO", L.DIAG_UNPRICED, table.concat(parts, ", "))
    end
    if not Addon.PassesProfitFilter(details.value) then
        Addon.Log("INFO", L.DIAG_ROW_HIDDEN, L10n.TL("REASON_NEGATIVE"))
    end
end

local function printDiagnostics()
    local ready, reason = Core.GetStatus()
    local reasonText = L.ST_YES
    if not ready then reasonText = L10n.TL(reason or "REASON_AUCTIONATOR") end

    Addon.Log("INFO", L.DIAG_TITLE)
    Addon.Log("INFO", L.DIAG_VERSION, Addon.VERSION)
    Addon.Log("INFO", L.DIAG_AUCTIONATOR, reasonText)
    Addon.Log("INFO", L.DIAG_DB, (_G.Auctionator and type(Auctionator.Database) == "table")
        and L.ST_YES or L.ST_NOT_READY)
    Addon.Log("INFO", L.DIAG_RECIPE_LIST, UI.IsHooked() and L.ST_YES or L.ST_NOT_HOOKED)
    Addon.Log("INFO", L.DIAG_AH_TOOLTIP, UI.IsTooltipHooked()
        and (UI.GetTooltipHookMode() or L.ST_YES) or L.ST_NOT_HOOKED)
    Addon.Log("INFO", L.DIAG_RECIPE_MAP, recipeMapSize())
    Addon.Log("INFO", L.DIAG_ADV, Addon.IsAdvEnabled() and L.ST_ON or L.ST_OFF)
    local advStats = UI.GetAdvStats()
    Addon.Log("INFO", L.DIAG_ADV_STATS,
        tostring(advStats.builds or 0), tostring(advStats.FullUpdate or 0),
        tostring(advStats.FlushDataProvider or 0), tostring(advStats.SetDataProvider or 0))
    local log = UI.GetTooltipLog()
    Addon.Log("INFO", L.DIAG_TOOLTIP_LOG)
    if #log == 0 then
        Addon.Log("INFO", L.DIAG_TOOLTIP_EMPTY)
    else
        for _, entry in ipairs(log) do
            local state
            if entry.value ~= nil then
                state = L10n.TL("DIAG_TOOLTIP_OK", Addon.FormatProfit(entry.value, false))
            else
                state = L10n.TL(entry.reason or "REASON_ERROR")
            end
            Addon.Log("INFO", L.DIAG_TOOLTIP_ITEM,
                tostring(entry.itemID or "?"), tostring(entry.spell or "?"), state)
        end
    end
    Addon.Log("INFO", L.DIAG_ROWS, UI.RefreshVisibleRows() or 0)
    printSelectedRecipe()
end

local function handleCommand(message)
    message = (message or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

    if message == "" or message == "status" then
        printStatus()
    elseif message == "on" then
        Addon.SetEnabled(true)
        UI.RefreshVisibleRows()
        Addon.Log("INFO", L.CMD_ON)
    elseif message == "off" then
        Addon.SetEnabled(false)
        UI.RefreshVisibleRows()
        Addon.Log("INFO", L.CMD_OFF)
    elseif message == "debug" then
        printDiagnostics()
    elseif message == "explore" then
        UI.DumpRecipeListStructure()
    elseif message == "header" then
        UI.DumpProfessionHeader()
    elseif message == "ah" then
        Addon.Log("INFO", L.DIAG_AH_TOOLTIP, statusText(Addon.IsAuctionTooltipEnabled()))
    elseif message == "ah on" then
        Addon.SetAuctionTooltipEnabled(true)
        Addon.Log("INFO", L.CMD_AH_ON)
    elseif message == "ah off" then
        Addon.SetAuctionTooltipEnabled(false)
        Addon.Log("INFO", L.CMD_AH_OFF)
    elseif message == "adv" then
        Addon.Log("INFO", L.DIAG_ADV, statusText(Addon.IsAdvEnabled()))
    elseif message == "adv on" then
        Addon.SetAdvEnabled(true)
        UI.SyncAdvCheck()
        UI.EnsureProfitableSection(true)
        Addon.Log("INFO", L.CMD_ADV_ON)
    elseif message == "adv off" then
        Addon.SetAdvEnabled(false)
        UI.SyncAdvCheck()
        UI.RemoveProfitableSection()
        Addon.Log("INFO", L.CMD_ADV_OFF)
    elseif message == "adv build" then
        local ok, count = UI.RebuildProfitableSection()
        Addon.Log("INFO", L.DIAG_ADV_RESULT, statusText(ok), tostring(count))
    elseif message:match("^min") then
        local value = message:match("^min%s+(.+)$")
        if value then
            local copper = UI.ApplyFilterBox(value)
            Addon.Log("INFO", L.CMD_MIN, tostring(copper / 10000))
        else
            UI.SyncFilterBox()
            Addon.Log("INFO", L.FILTER_TIP)
        end
    else
        Addon.Log("INFO", L.CMD_HELP)
    end
end

SLASH_PROFESSIONSPROFIT1 = "/pp"
SLASH_PROFESSIONSPROFIT2 = "/craftprofit"
SlashCmdList["PROFESSIONSPROFIT"] = handleCommand

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("SKILL_LINES_CHANGED")
-- Optional: names differ between auction house flavours, so register defensively.
pcall(frame.RegisterEvent, frame, "AUCTION_HOUSE_CLOSED")
pcall(frame.RegisterEvent, frame, "AUCTION_HOUSE_SHOW")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == Addon.NAME then
            Addon.EnsureDB()
            L10n.SetLocale(L10n.DetectLocale())
        end
        UI.TryHook()
    elseif event == "PLAYER_LOGIN" then
        Addon.EnsureDB()
        if L10n.GetLocale() == nil then L10n.SetLocale(L10n.DetectLocale()) end
        UI.TryHook()
    elseif event == "PLAYER_ENTERING_WORLD" then
        UI.TryHook()
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
        UI.TryHook()
        UI.RequestRefresh()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        -- A scan usually finishes right before the auction window is closed.
        Core.Invalidate()
        UI.RequestRefresh()
    elseif event == "AUCTION_HOUSE_SHOW" then
        UI.RequestRefresh()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if UI.GetRecipeScrollBox() then UI.RequestRefresh() end
    elseif event == "SKILL_LINES_CHANGED" then
        if UI.GetRecipeScrollBox() then UI.RequestRefresh() end
    end
end)
