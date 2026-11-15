-- Core.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Reads Auctionator prices and asks Auctionator itself for the craft cost, then applies
-- Auctionator's own profit arithmetic (Constants.AfterAHCut and its rounding rule).
-- No own economy: the resulting number matches the "Доход" line of the Auctionator
-- crafting panel for the same recipe with default reagents.

local Addon = _G.ProfessionsProfit
local Core = {}
Addon.Core = Core

local Config = Addon.Config

Core._cache = {}
Core._version = 0
Core._subscribed = false
Core._lastReason = nil

local function auctionator()
    local A = _G.Auctionator
    if type(A) ~= "table" then return nil end
    return A
end

-- Returns true, nil when everything is ready; otherwise false, reasonKey.
function Core.GetStatus()
    local A = auctionator()
    if not A then
        Core._lastReason = "REASON_AUCTIONATOR"
        return false, "REASON_AUCTIONATOR"
    end
    if type(A.API) ~= "table" or type(A.API.v1) ~= "table" then
        Core._lastReason = "REASON_API"
        return false, "REASON_API"
    end
    if type(A.API.v1.GetAuctionPriceByItemID) ~= "function"
        or type(A.API.v1.GetAuctionPriceByItemLink) ~= "function" then
        Core._lastReason = "REASON_PRICE"
        return false, "REASON_PRICE"
    end
    if type(A.Database) ~= "table" then
        Core._lastReason = "REASON_DB"
        return false, "REASON_DB"
    end
    if type(A.CraftingInfo) ~= "table"
        or type(A.CraftingInfo.CalculateCraftCost) ~= "function" then
        Core._lastReason = "REASON_CRAFTING"
        return false, "REASON_CRAFTING"
    end
    if type(A.Constants) ~= "table" or type(A.Constants.AfterAHCut) ~= "number" then
        Core._lastReason = "REASON_CONSTANTS"
        return false, "REASON_CONSTANTS"
    end
    Core._lastReason = nil
    return true, nil
end

function Core.GetLastReason()
    return Core._lastReason
end

local function callAPI(name, ...)
    local A = auctionator()
    local v1 = A and A.API and A.API.v1
    local fn = v1 and v1[name]
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, Config.CALLER_ID, ...)
    if not ok then return nil end
    return result
end

function Core.GetAuctionPriceByItemID(itemID)
    if type(itemID) ~= "number" then return nil end
    return callAPI("GetAuctionPriceByItemID", itemID)
end

function Core.GetAuctionPriceByItemLink(itemLink)
    if type(itemLink) ~= "string" then return nil end
    return callAPI("GetAuctionPriceByItemLink", itemLink)
end

function Core.GetVendorPriceByItemID(itemID)
    if type(itemID) ~= "number" then return nil end
    return callAPI("GetVendorPriceByItemID", itemID)
end

-- Auctionator picks vendor price first, then auction price (plus a 5x sanity rule).
-- For "is this price known at all" only presence matters.
local function hasPrice(itemID)
    if type(itemID) ~= "number" then return false end
    if Core.GetVendorPriceByItemID(itemID) ~= nil then return true end
    return Core.GetAuctionPriceByItemID(itemID) ~= nil
end

-- Transaction factory: the same object Auctionator uses for its cheapest-quality cost.
local function createTransaction(schematic)
    local create = _G.CreateProfessionsRecipeTransaction
    if type(create) == "function" then
        local ok, transaction = pcall(create, schematic)
        if ok and type(transaction) == "table" then return transaction end
    end
    -- Fallback: no allocations, empty reagent list - same as "nothing selected".
    return {
        GetAllocations = function() return nil end,
        CreateCraftingReagentInfoTbl = function() return {} end,
        GetAllocationItemGUID = function() return nil end,
        IsApplyingConcentration = function() return false end,
    }
end
Addon.CreateTransaction = createTransaction

local function reagentSlotType()
    local craftingType = _G.Enum and Enum.CraftingReagentType
    return craftingType and craftingType.Basic or nil
end

-- Reagent slots that have no price at all (used for the "~" mark and diagnostics).
function Core.CollectUnpriced(schematic)
    local unpriced = {}
    local slots = schematic and schematic.reagentSlotSchematics
    if type(slots) ~= "table" then return unpriced end
    local basicType = reagentSlotType()
    for _, slot in ipairs(slots) do
        local slotType = slot.reagentType
        if slotType == nil or basicType == nil or slotType == basicType then
            local reagents = slot.reagents
            if type(reagents) == "table" and #reagents > 0 then
                local priced = false
                for _, reagent in ipairs(reagents) do
                    if hasPrice(reagent.itemID) then
                        priced = true
                        break
                    end
                end
                if not priced then
                    local itemID = reagents[1] and reagents[1].itemID
                    if type(itemID) == "number" then table.insert(unpriced, itemID) end
                end
            end
        end
    end
    return unpriced
end

-- Auctionator's own profit arithmetic (CalculateProfitFromCosts in
-- Source_Mainline/CraftingInfo/Professions.lua).
local function profitFromCosts(A, outputUnitPrice, cost, count)
    local gross = outputUnitPrice * count * A.Constants.AfterAHCut
    local profit = gross - cost
    if not A.Constants.IsForever then
        profit = math.floor(math.floor(profit) / 100) * 100
    end
    return profit
end

local function resolveEnchantOutput(A, recipeID)
    local map = A.CraftingInfo.EnchantSpellsToItems
    local ids = type(map) == "table" and map[recipeID] or nil
    local itemID = type(ids) == "table" and ids[1] or nil
    if type(itemID) ~= "number" then return nil end
    return itemID
end

-- Full details for one recipe. Returns nil + a locale reason key when the row must stay empty.
local function compute(recipeID)
    local A = auctionator()
    if not A or type(_G.C_TradeSkillUI) ~= "table" then return nil, "REASON_AUCTIONATOR" end
    if type(C_TradeSkillUI.GetRecipeInfo) ~= "function" then return nil, "REASON_API" end

    local recipeInfo = C_TradeSkillUI.GetRecipeInfo(recipeID)
    if type(recipeInfo) ~= "table" then return nil, "REASON_RECIPE_INFO" end

    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
    if type(schematic) ~= "table" then return nil, "REASON_SCHEMATIC" end

    local transaction = createTransaction(schematic)
    local cost = A.CraftingInfo.CalculateCraftCost(schematic, transaction)
    if type(cost) ~= "number" then return nil, "REASON_CALC" end

    local count = schematic.quantityMin
    if type(count) ~= "number" or count <= 0 then count = 1 end

    local outputPrice, outputLink, outputItemID
    if recipeInfo.isEnchantingRecipe then
        outputItemID = resolveEnchantOutput(A, recipeID)
        if not outputItemID then return nil, "REASON_OUTPUT_LINK" end
        outputPrice = Core.GetAuctionPriceByItemID(outputItemID)
        local vellumID = A.Constants.EnchantingVellumID
        if type(vellumID) == "number" then
            cost = cost + (Core.GetVendorPriceByItemID(vellumID) or 0)
        end
    else
        local reagentTable = transaction:CreateCraftingReagentInfoTbl()
        local allocationGUID = transaction:GetAllocationItemGUID()
        local concentration = transaction:IsApplyingConcentration()

        local qualityItemIDs = C_TradeSkillUI.GetRecipeQualityItemIDs
            and C_TradeSkillUI.GetRecipeQualityItemIDs(recipeID) or nil
        local multiQuality = type(qualityItemIDs) == "table" and #qualityItemIDs > 1

        if not multiQuality then
            local outputData = C_TradeSkillUI.GetRecipeOutputItemData(
                recipeID, reagentTable, allocationGUID, nil)
            outputLink = outputData and outputData.hyperlink
        else
            local qualityOverride
            if type(C_TradeSkillUI.GetCraftingOperationInfo) == "function" then
                local operationInfo = C_TradeSkillUI.GetCraftingOperationInfo(
                    recipeID, reagentTable, allocationGUID, concentration)
                if operationInfo and type(recipeInfo.qualityIDs) == "table" then
                    qualityOverride = recipeInfo.qualityIDs[operationInfo.craftingQuality]
                end
            end
            local qualities = C_TradeSkillUI.GetQualitiesForRecipe
                and C_TradeSkillUI.GetQualitiesForRecipe(recipeID) or nil
            local index = qualityOverride and qualities and _G.tIndexOf
                and tIndexOf(qualities, qualityOverride) or nil
            outputItemID = index and qualityItemIDs[index] or qualityItemIDs[1]
            local getItemInfo = (_G.C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
            if type(getItemInfo) == "function" and type(outputItemID) == "number" then
                local _, link = getItemInfo(outputItemID)
                outputLink = link
            end
        end

        if type(outputLink) ~= "string" then return nil, "REASON_OUTPUT_LINK" end
        if type(outputItemID) ~= "number" then
            outputItemID = tonumber(string.match(outputLink, "item:(%d+)"))
        end
        outputPrice = Core.GetAuctionPriceByItemLink(outputLink)
    end

    -- "Нет цены на крафт-предмет - не выводим": no invented numbers.
    if type(outputPrice) ~= "number" then return nil, "REASON_OUTPUT_PRICE" end

    local unpriced = Core.CollectUnpriced(schematic)
    local value = profitFromCosts(A, outputPrice, cost, count)
    return {
        value = value,
        partial = #unpriced > 0,
        cost = cost,
        outputPrice = outputPrice,
        outputLink = outputLink,
        outputItemID = outputItemID,
        unpriced = unpriced,
    }
end

function Core.ComputeProfit(recipeID)
    local ok, details, reason = pcall(compute, recipeID)
    if not ok then return nil, "REASON_ERROR" end
    return details, reason
end

function Core.Invalidate()
    Core._version = Core._version + 1
    Core._cache = {}
end

function Core.GetProfit(recipeID)
    if type(recipeID) ~= "number" then return nil end
    local ready = Core.GetStatus()
    if not ready then return nil end

    local cached = Core._cache[recipeID]
    if cached and cached.version == Core._version then
        return cached.result
    end

    local result = Core.ComputeProfit(recipeID)
    if result then
        Core._cache[recipeID] = { version = Core._version, result = result }
    end
    return result
end

-- Subscribe to Auctionator price database updates (guarded: the API is optional).
function Core.RegisterAuctionator()
    if Core._subscribed then return true end
    local A = auctionator()
    local v1 = A and A.API and A.API.v1
    local register = v1 and v1.RegisterForDBUpdate
    if type(register) ~= "function" then return false end

    local ok = pcall(register, Config.CALLER_ID, function()
        Core.Invalidate()
        local UI = Addon.UI
        if UI and UI.RequestRefresh then UI.RequestRefresh() end
    end)
    Core._subscribed = ok
    return ok
end

_G.ProfessionsProfit = Addon
