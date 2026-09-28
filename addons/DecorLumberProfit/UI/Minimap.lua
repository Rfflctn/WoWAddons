-- UI/Minimap.lua | DecorLumberProfit | Retail 12.1.0
-- Кнопка аддона у миникарты (draggable) + регистрация в Addon Compartment.
-- Порт из MacrosIconSwitcher/Minimap.lua: все нюансы уже учтены
-- (локал M вместо Minimap, чтобы не затенять глобальный фрейм миникарты;
-- динамический радиус с учётом размера/скейла карты; гарды Compartment).
-- Видимость — DecorLumberProfitDB.minimap.hidden (дефолт: показана).
-- WoW Lua 5.1: no goto, no //, no bitwise ops. No WoW calls at top level.

local Addon = _G.DecorLumberProfit
local L10n = _G.DecorLumberProfitL10n
local L = L10n.L
local Config = _G.DecorLumberProfitConfig
local UI = _G.DecorLumberProfitUI

local M = {}
Addon.Minimap = M

local btn = nil
local DEFAULT_ANGLE = math.rad(-80)
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local function ResolveIcon()
    local mc = Config.MINIMAP or {}
    return mc.ICON or mc.FALLBACK_ICON or 134400
end

local function getMinimap()
    local db = _G.DecorLumberProfitDB
    if db and type(db.minimap) == "table" then return db.minimap end
    return nil
end

local function ensureMinimap()
    local db = _G.DecorLumberProfitDB
    if type(db) ~= "table" then
        _G.DecorLumberProfitDB = {}
        db = _G.DecorLumberProfitDB
    end
    if type(db.minimap) ~= "table" then db.minimap = {} end
    if db.minimap.hidden == nil then db.minimap.hidden = false end
    if type(db.minimap.angle) ~= "number" then db.minimap.angle = DEFAULT_ANGLE end
    return db.minimap
end

local function position(angle)
    if not btn then return end
    local mm = ensureMinimap()
    mm.angle = angle
    -- Динамический радиус: следует за размером миникарты И её скейлом
    -- (GetWidth уже включает скейл фрейма, оффсеты SetPoint скейлятся с кнопкой).
    local pad = (Config.MINIMAP and Config.MINIMAP.PADDING) or 4
    local radius = 84
    if Minimap and Minimap.GetWidth then
        radius = (Minimap:GetWidth() or 160) / 2 + pad
    end
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function M.IsHidden()
    local mm = getMinimap()
    return (mm and mm.hidden) and true or false
end

function M.SetHidden(hidden)
    local mm = ensureMinimap()
    mm.hidden = hidden and true or false
    if btn then
        if mm.hidden then
            btn:Hide()
        else
            position(type(mm.angle) == "number" and mm.angle or DEFAULT_ANGLE)
            btn:Show()
        end
    end
end

function M.Toggle()
    M.SetHidden(not M.IsHidden())
end

local function createButton()
    btn = CreateFrame("Button", "DecorLumberProfitMinimapButton", Minimap)
    btn:SetFrameStrata("MEDIUM")
    btn:SetSize(31, 31)
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("AnyUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    icon:SetTexture(ResolveIcon())
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    btn.icon = icon

    local overlay = btn:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetPoint("TOPLEFT", btn, "TOPLEFT", -1, 0)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    btn.overlay = overlay

    btn:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            M.Toggle() -- спрятать саму кнопку; вернуть: /dlp minimap on
        else
            UI.Toggle()
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(L.TITLE, 1, 1, 1, 1, true)
        GameTooltip:AddLine(L.TIP_MINIMAP, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    btn:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", function(self)
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local px, py = GetCursorPosition()
            px, py = px / scale, py / scale
            position(atan2(py - my, px - mx))
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self:UnlockHighlight()
        self:SetScript("OnUpdate", nil)
    end)
end

-- Создаёт/цепляет кнопку после доступности SavedVariables. Безопасно звать повторно.
function M.Ensure()
    if btn then
        if M.IsHidden() then btn:Hide() else btn:Show() end
        return btn
    end
    local ok, result = pcall(createButton)
    if not ok then
        Addon.Log("WARN", "Minimap", "button creation failed: %s", tostring(result))
        btn = nil
        return nil
    end
    if M.IsHidden() then
        btn:Hide()
    else
        local mm = getMinimap()
        position((mm and type(mm.angle) == "number") and mm.angle or DEFAULT_ANGLE)
        btn:Show()
    end
    return btn
end

-- Addon Compartment (клиентское меню аддонов). С гардами: падение = WARN.
function M.RegisterCompartment()
    if M._compartment then return end
    if type(AddonCompartmentFrame) ~= "table" or type(AddonCompartmentFrame.RegisterAddon) ~= "function" then
        return
    end
    local ok = pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
        name = Addon.NAME,
        icon = ResolveIcon(),
        title = L.TITLE,
        onClick = function() UI.Toggle() end,
    })
    if ok then
        M._compartment = true
    else
        Addon.Log("WARN", "Minimap", "AddonCompartment registration failed")
    end
end
