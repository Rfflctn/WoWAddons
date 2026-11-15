-- UI.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Adds the Auctionator "Доход" value to every row of the professions recipe list.
-- The recipe list rows are ordinary (not secure) frames, so hooking their Init is safe:
-- Blizzard calls it every time a row is (re)used while scrolling.

local Addon = _G.ProfessionsProfit
local UI = {}
Addon.UI = UI

local Config = Addon.Config
local Core = Addon.Core

UI._hooked = false
UI._refreshQueued = false
UI._rowCount = 0

-- ==== Row label ====

local function ensureLabel(button)
    local label = button.ProfessionsProfit_Label
    if label then return label end

    label = button:CreateFontString(nil, "OVERLAY", Config.FONT)
    label:SetPoint("RIGHT", button, "RIGHT", Config.LABEL_X, 0)
    label:SetJustifyH("RIGHT")
    label:SetWordWrap(false)
    label:Hide()
    button.ProfessionsProfit_Label = label
    return label
end

local function hideRow(button)
    local label = button and button.ProfessionsProfit_Label
    if label then label:Hide() end
end

-- Keep the recipe name from sliding under our value: Blizzard already clamps
-- Label width for the craftable Count, we only shrink it further when needed.
local function fitLabel(button, label)
    local width = button:GetWidth()
    local labelWidth = label:GetStringWidth()
    if type(width) ~= "number" or width <= 0 then return end
    if type(labelWidth) ~= "number" or labelWidth <= 0 then return end

    local name = button.Label
    if not name then return end

    local countWidth = 0
    local count = button.Count
    if type(count) == "table" and count:IsShown() then
        local textWidth = count:GetStringWidth()
        if type(textWidth) == "number" then countWidth = textWidth end
    end

    local maxWidth = width - labelWidth - countWidth - math.abs(Config.LABEL_X) - 6
    local current = name:GetWidth()
    if maxWidth > 0 and type(current) == "number" and current > maxWidth then
        name:SetWidth(maxWidth)
    end
end

function UI.UpdateRow(button)
    if type(button) ~= "table" then return end
    if not Addon.IsEnabled() then hideRow(button); return end

    local recipeID = button.ProfessionsProfit_RecipeID
    if type(recipeID) ~= "number" then hideRow(button); return end

    local result = Core.GetProfit(recipeID)
    if not result then hideRow(button); return end
    if Config.HIDE_NON_POSITIVE and result.value <= 0 then hideRow(button); return end

    local label = ensureLabel(button)
    label:SetText(Addon.FormatProfit(result.value, result.partial))
    local color = result.partial and Config.COLOR_PARTIAL or Config.COLOR_PROFIT
    label:SetVertexColor(color[1], color[2], color[3])
    label:Show()
    fitLabel(button, label)
end

local function resolveRecipeInfo(data)
    if type(data) ~= "table" then return nil end
    local recipeInfo = data.recipeInfo
    if type(recipeInfo) ~= "table" then return nil end

    -- Mirror Blizzard: a row may display the highest learned rank of the recipe.
    local professions = _G.Professions
    if type(professions) == "table" and type(professions.GetHighestLearnedRecipe) == "function" then
        local highest = Addon.SafeCall(professions.GetHighestLearnedRecipe, recipeInfo)
        if type(highest) == "table" then return highest end
    end
    return recipeInfo
end

local function nodeRecipeID(node)
    if type(node) ~= "table" then return nil end
    local getData = node.GetData
    if type(getData) ~= "function" then return nil end
    local data = Addon.SafeCall(getData, node)
    local recipeInfo = resolveRecipeInfo(data)
    local recipeID = recipeInfo and recipeInfo.recipeID
    if type(recipeID) == "number" then return recipeID end
    return nil
end

-- Blizzard: ProfessionsRecipeListRecipeMixin:Init(node, hideCraftableCount)
function UI.OnRowInit(button, node)
    if type(button) ~= "table" then return end
    local recipeID = nodeRecipeID(node)
    if not recipeID then
        button.ProfessionsProfit_RecipeID = nil
        hideRow(button)
        return
    end
    button.ProfessionsProfit_RecipeID = recipeID
    UI.UpdateRow(button)
end

-- ==== Visible rows refresh (price DB updates) ====

function UI.GetRecipeScrollBox()
    local frame = _G.ProfessionsFrame
    local page = frame and frame.CraftingPage
    if not page then return nil end
    if page.RecipeScrollBox then return page.RecipeScrollBox end
    local list = page.RecipeList
    return list and list.ScrollBox or nil
end

local function refreshButton(button)
    if type(button) ~= "table" then return end

    local recipeID = button.ProfessionsProfit_RecipeID
    if not recipeID then
        local getElementData = button.GetElementData
        if type(getElementData) == "function" then
            local node = Addon.SafeCall(getElementData, button)
            recipeID = nodeRecipeID(node)
            if recipeID then button.ProfessionsProfit_RecipeID = recipeID end
        end
    end
    -- Category headers and dividers live in the same scrollbox: leave them alone.
    if not recipeID then return end

    -- Rows pooled before the hook keep the old Init method: point them at the hooked one
    -- so the next Blizzard redraw goes through our post-hook as well.
    local mixin = _G.ProfessionsRecipeListRecipeMixin
    if type(mixin) == "table" and type(mixin.Init) == "function" and button.Init ~= mixin.Init then
        button.Init = mixin.Init
    end

    UI.UpdateRow(button)
    UI._rowCount = UI._rowCount + 1
end

local function refreshContainer(container)
    if type(container) ~= "table" then return end
    local getChildren = container.GetChildren
    if type(getChildren) ~= "function" then return end
    local children = Addon.SafeCall(getChildren, container)
    if type(children) ~= "table" then return end
    for _, child in ipairs(children) do
        refreshButton(child)
    end
end

function UI.RefreshVisibleRows()
    UI._rowCount = 0
    local scrollBox = UI.GetRecipeScrollBox()
    if not scrollBox then return 0 end

    local ok = pcall(function()
        refreshContainer(scrollBox)
        local target = scrollBox.ScrollTarget
        if type(target) ~= "table" and type(scrollBox.GetTarget) == "function" then
            target = Addon.SafeCall(scrollBox.GetTarget, scrollBox)
        end
        refreshContainer(target)
    end)
    if not ok then return 0 end
    return UI._rowCount
end

function UI.RequestRefresh()
    if UI._refreshQueued then return end
    UI._refreshQueued = true
    local delay = Config.REFRESH_DELAY or 1
    if type(_G.C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(delay, function()
            UI._refreshQueued = false
            UI.RefreshVisibleRows()
        end)
    else
        UI._refreshQueued = false
        UI.RefreshVisibleRows()
    end
end

-- ==== Hook installation ====

function UI.TryHook()
    local mixin = _G.ProfessionsRecipeListRecipeMixin
    if type(mixin) ~= "table" or type(mixin.Init) ~= "function" then
        return false, "REASON_MIXIN"
    end

    if not UI._hooked then
        hooksecurefunc(mixin, "Init", UI.OnRowInit)
        UI._hooked = true
    end

    Core.RegisterAuctionator()

    -- Rows may have been created before the hook (e.g. the list was built earlier).
    if UI.GetRecipeScrollBox() then
        if type(_G.C_Timer) == "table" and type(C_Timer.After) == "function" then
            C_Timer.After(0, function() UI.RefreshVisibleRows() end)
        else
            UI.RefreshVisibleRows()
        end
    end
    return true, nil
end

function UI.IsHooked()
    return UI._hooked
end

_G.ProfessionsProfit = Addon
