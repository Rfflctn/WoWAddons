-- UI.lua | CombatLogReminder | Retail 12.1.0
-- The on-screen alert shown when entering an instance with combat logging off.
-- Built lazily on first use and reused afterwards. No game logic here (see Core.lua).
--
-- Two action buttons:
--   * macroBtn  - SecureActionButtonTemplate (type="macro") that runs the player's OWN
--                 combat-log macro; shown when such a macro is found.
--   * enable    - insecure fallback: calls LoggingCombat(true) directly.
-- plus a best-effort glow on the macro's (standard) action bar button.

local Addon = _G.CombatLogReminder
local L10n = _G.CombatLogReminderL10n
local L = L10n.L
local TL = L10n.TL
local Config = _G.CombatLogReminderConfig

local UI = {}
Addon.UI = UI

local unpack = unpack or table.unpack

UI.FRAME_NAME = "CombatLogReminderAlert"
UI.GLOW_NAME = "CombatLogReminderGlow"
UI._frame = nil
UI._gen = 0 -- invalidates the pending auto-hide timer after a new alert
UI._glow = nil

local function inCombatLockdown()
    return type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown()
end

local function playAlertSound()
    if not Addon.Core.IsSoundEnabled() then return end
    local kit = (_G.SOUNDKIT and _G.SOUNDKIT.RAID_WARNING) or Config.SOUND.RAID_WARNING
    if type(_G.PlaySound) == "function" and kit then
        pcall(_G.PlaySound, kit)
    end
end

-- ---------------------------------------------------------------------------
-- Best-effort highlight of the macro's button on the standard action bars.
-- ---------------------------------------------------------------------------

function UI.HideHighlight()
    if UI._glow then UI._glow:Hide() end
end

-- Resolve an action slot to a standard action bar button. Custom action bar addons
-- replace these frames, so a miss is expected and simply skips the highlight.
function UI.FindStandardButton(slot)
    if type(slot) ~= "number" then return nil end
    for _, base in ipairs(Config.HIGHLIGHT.buttonBases) do
        for i = 1, Config.HIGHLIGHT.buttonsPerBar do
            local button = _G[base .. i]
            -- `button.action` is the slot the standard frame currently represents.
            if button and button.action == slot then return button end
        end
    end
    return nil
end

local function ensureGlow()
    if UI._glow then return UI._glow end
    local g = CreateFrame("Frame", UI.GLOW_NAME, UIParent)
    g:SetFrameStrata("HIGH")
    local tex = g:CreateTexture(nil, "BACKGROUND")
    tex:SetAllPoints(g)
    tex:SetTexture(Config.HIGHLIGHT.GLOW_TEXTURE)
    tex:SetBlendMode("ADD")
    tex:SetVertexColor(unpack(Config.HIGHLIGHT.GLOW_COLOR))
    g.tex = tex
    g._t = 0
    g:SetScript("OnUpdate", function(self, elapsed)
        self._t = self._t + elapsed
        self.tex:SetAlpha(0.45 + 0.35 * math.sin(self._t * 4))
    end)
    g:Hide()
    UI._glow = g
    return g
end

-- macroIndex: the macro's slot; called on show. No-op when disabled or unresolvable.
function UI.UpdateHighlight(macroIndex)
    UI.HideHighlight()
    if not Addon.Core.IsHighlightEnabled() then return end
    if type(macroIndex) ~= "number" then return end

    local slots = Addon.Core.FindMacroActionSlots(macroIndex)
    local button
    for _, slot in ipairs(slots) do
        button = UI.FindStandardButton(slot)
        if button then break end
    end
    if not button then
        -- Expected with custom action bars or when the macro is not on a bar.
        Addon.Log("INFO", "UI", "no standard action button for macro (slots=%d)", #slots)
        return
    end

    local g = ensureGlow()
    local pad = Config.HIGHLIGHT.PADDING
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", button, "TOPLEFT", -pad, pad)
    g:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", pad, -pad)
    g:SetFrameStrata(button:GetFrameStrata())
    g:SetFrameLevel(button:GetFrameLevel() + 5)
    g._t = 0
    g:Show()
end

-- ---------------------------------------------------------------------------
-- Alert
-- ---------------------------------------------------------------------------

function UI.HideAlert()
    UI._gen = UI._gen + 1 -- cancel the auto-hide timer
    UI.HideHighlight()
    if UI._frame then UI._frame:Hide() end
end

-- Point the secure macro button at the player's macro, or fall back to the
-- built-in "Enable" button. Secure attributes may only be changed out of combat.
local function configureMacroButton(f)
    local index, name, icon = Addon.Core.FindCombatLogMacro()
    if index and name then
        if not inCombatLockdown() then
            f.macroBtn:SetAttribute("type", "macro")
            f.macroBtn:SetAttribute("macro", name) -- RunMacro accepts a name or a slot
            -- Both directions are required: SecureActionButton_OnClick picks the direction
            -- from the ActionButtonUseKeyDown CVar (default ON = run on mouse-down).
            -- Registering only Up makes the click a no-op when that CVar is ON.
            f.macroBtn:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
            if icon then
                if pcall(f.macroBtn.icon.SetTexture, f.macroBtn.icon, icon) then
                    f.macroBtn.icon:Show()
                else
                    f.macroBtn.icon:Hide()
                end
            else
                f.macroBtn.icon:Hide()
            end
        elseif not f.macroBtn:GetAttribute("macro") then
            -- Attributes cannot be written in combat and none were set yet:
            -- fall back to the insecure Enable button for this alert.
            f.macroBtn:Hide()
            f.enable:Show()
            return nil
        end
        f.macroBtn.label:SetText(TL("BTN_RUN_MACRO", name))
        f.macroBtn.macroName = name
        f.macroBtn:Show()
        f.enable:Hide()
    else
        f.macroBtn:Hide()
        f.enable:Show()
        f.status:SetText("")
    end
    return index
end

function UI.ShowAlert(instanceName)
    local f = UI.Build()
    local text = tostring(instanceName or "?")
    f.body:SetText(TL("ALERT_BODY", text))
    f.status:SetText("")

    local macroIndex = configureMacroButton(f)
    f:Show()
    UI.UpdateHighlight(macroIndex)
    playAlertSound()

    -- Chat history + the standard error frame, so the alert is not missed if the
    -- frame was hidden or the player is looking at another part of the screen.
    local body = TL("ALERT_BODY", text)
    print("|cffff5555" .. Addon.NAME .. "|r: " .. body)
    local ef = _G.UIErrorsFrame
    if ef and type(ef.AddMessage) == "function" then
        pcall(ef.AddMessage, ef, body, 1, 0.35, 0.35, 1, 8)
    end

    UI._gen = UI._gen + 1
    local gen = UI._gen
    if _G.C_Timer and type(_G.C_Timer.After) == "function" then
        _G.C_Timer.After(Config.UI.ALERT_SECONDS, function()
            if UI._gen == gen then UI.HideAlert() end
        end)
    end
    return true
end

function UI.Build()
    if UI._frame then return UI._frame end
    local C = Config.UI
    local BW = C.BUTTON_WIDTH

    local f = CreateFrame("Frame", UI.FRAME_NAME, UIParent, "BackdropTemplate")
    f:SetSize(C.WIDTH, C.HEIGHT)
    f:SetPoint("TOP", UIParent, "TOP", 0, -C.TOP_OFFSET)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", f, "TOP", 0, -14)
    title:SetText(L.ALERT_TITLE)
    title:SetTextColor(unpack(Config.COLORS.TITLE))
    f.title = title

    local body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOP", title, "BOTTOM", 0, -10)
    body:SetWidth(C.WIDTH - 40)
    body:SetJustifyH("CENTER")
    body:SetTextColor(unpack(Config.COLORS.TEXT))
    f.body = body

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOP", body, "BOTTOM", 0, -6)
    hint:SetWidth(C.WIDTH - 40)
    hint:SetJustifyH("CENTER")
    hint:SetText(L.ALERT_HINT)
    hint:SetTextColor(unpack(Config.COLORS.HINT))
    f.hint = hint

    local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOM", f, "BOTTOM", 0, 40)
    status:SetWidth(C.WIDTH - 40)
    status:SetJustifyH("CENTER")
    f.status = status

    -- The player's own macro, run through the secure action button template
    -- (RunMacro/RunMacroText are protected and cannot be called from OnClick).
    local macroBtn = CreateFrame("Button", UI.FRAME_NAME .. "Macro", f,
        "SecureActionButtonTemplate, BackdropTemplate")
    macroBtn:SetSize(BW, 24)
    macroBtn:SetPoint("BOTTOM", f, "BOTTOM", -90, 12)
    macroBtn:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    macroBtn:SetBackdropColor(0.15, 0.15, 0.15, 0.9)
    macroBtn:SetBackdropBorderColor(unpack(Config.COLORS.TITLE))

    local icon = macroBtn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", macroBtn, "LEFT", 4, 0)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    macroBtn.icon = icon

    local label = macroBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", icon, "RIGHT", 4, 0)
    label:SetPoint("RIGHT", macroBtn, "RIGHT", -4, 0)
    label:SetJustifyH("CENTER")
    macroBtn.label = label

    macroBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(TL("BTN_RUN_MACRO", self.macroName or "?"), 1, 1, 1, 1, true)
        GameTooltip:AddLine(L.TIP_RUN_MACRO, 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    macroBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- PostClick (not OnClick) so the secure action handler is not overridden. The alert
    -- is hidden only after the macro really turned logging on: the click direction
    -- (down vs up) is decided by the client, so the alert must not disappear on the
    -- first half of the click.
    macroBtn:HookScript("PostClick", function()
        if _G.C_Timer and type(_G.C_Timer.After) == "function" then
            _G.C_Timer.After(0.5, function()
                if Addon.Core.IsLoggingEnabled() then UI.HideAlert() end
            end)
        end
    end)
    f.macroBtn = macroBtn

    local btnEnable = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnEnable:SetSize(BW, 24)
    btnEnable:SetPoint("BOTTOM", f, "BOTTOM", -90, 12)
    btnEnable:SetText(L.BTN_ENABLE)
    btnEnable:SetScript("OnClick", function()
        if Addon.Core.EnableLogging() then
            f.status:SetText(L.ST_ENABLED)
            f.status:SetTextColor(unpack(Config.COLORS.OK))
            UI.HideAlert()
        else
            f.status:SetText(L.ST_ENABLE_FAILED)
            f.status:SetTextColor(unpack(Config.COLORS.ERR))
        end
    end)
    f.enable = btnEnable

    local btnDismiss = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnDismiss:SetSize(BW, 24)
    btnDismiss:SetPoint("BOTTOM", f, "BOTTOM", 90, 12)
    btnDismiss:SetText(L.BTN_DISMISS)
    btnDismiss:SetScript("OnClick", function() UI.HideAlert() end)
    f.dismiss = btnDismiss

    f:Hide()
    UI._frame = f
    table.insert(UISpecialFrames, UI.FRAME_NAME)
    return f
end
