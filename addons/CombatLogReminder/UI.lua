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

    -- Anchor to the button's real icon when possible: enlarged/zoomed icons
    -- (bigger than the button frame) must be covered by the glow, not the frame.
    local target = button
    local icon = button.icon or button.Icon
    if icon and type(icon.IsShown) == "function" and icon:IsShown()
            and type(icon.GetWidth) == "function" and (icon:GetWidth() or 0) > 0 then
        target = icon
    end

    -- Scale-aware padding: corner anchors already follow the on-screen size,
    -- but the pixel padding must be scaled too, or it shrinks on enlarged buttons.
    local uiScale = 1
    if UIParent and type(UIParent.GetEffectiveScale) == "function" then
        uiScale = UIParent:GetEffectiveScale() or 1
    end
    local targetScale = 1
    if type(target.GetEffectiveScale) == "function" then
        targetScale = target:GetEffectiveScale() or 1
    end
    if uiScale == 0 then uiScale = 1 end
    local pad = Config.HIGHLIGHT.PADDING * (targetScale / uiScale)

    local g = ensureGlow()
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", target, "TOPLEFT", -pad, pad)
    g:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", pad, -pad)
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

-- Point the secure macro button at the resolved rule macro, or fall back to the
-- built-in "Enable" button. Secure attributes may only be changed out of combat.
-- macro: { index, name, icon } from Core.FindMatchingRules / GetFirstActiveMacro, or nil.
local function configureMacroButton(f, macro)
    local index, name, icon
    if macro then
        index, name, icon = macro.index, macro.name, macro.icon
    end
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
            f.macroName:Hide()
            f.enable:Show()
            return nil
        end
        f.macroName:SetText(TL("BTN_RUN_MACRO", name))
        f.macroName:Show()
        f.macroBtn.macroName = name
        f.macroBtn:Show()
        f.enable:Hide()
    else
        f.macroBtn:Hide()
        f.macroName:Hide()
        f.enable:Show()
        f.status:SetText("")
    end
    return index
end

function UI.ShowAlert(instanceName, macro)
    local f = UI.Build()
    local text = tostring(instanceName or "?")
    f.body:SetText(TL("ALERT_BODY", text))
    f.status:SetText("")

    local macroIndex = configureMacroButton(f, macro)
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
    f:SetPoint("CENTER", UIParent, "CENTER", C.CENTER_X, C.CENTER_Y)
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

    -- The player's own macro: a big square button in the middle of the window,
    -- run through the secure action button template (RunMacro/RunMacroText are
    -- protected and cannot be called from OnClick).
    local macroBtn = CreateFrame("Button", UI.FRAME_NAME .. "Macro", f,
        "SecureActionButtonTemplate, BackdropTemplate")
    macroBtn:SetSize(C.MACRO_SIZE, C.MACRO_SIZE)
    macroBtn:SetPoint("CENTER", f, "CENTER", 0, -12)
    macroBtn:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    macroBtn:SetBackdropColor(0.15, 0.15, 0.15, 0.9)
    macroBtn:SetBackdropBorderColor(unpack(Config.COLORS.TITLE))

    local icon = macroBtn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", macroBtn, "TOPLEFT", 8, -8)
    icon:SetPoint("BOTTOMRIGHT", macroBtn, "BOTTOMRIGHT", -8, 8)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    macroBtn.icon = icon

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

    local macroName = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    macroName:SetPoint("TOP", macroBtn, "BOTTOM", 0, -6)
    macroName:SetWidth(C.WIDTH - 40)
    macroName:SetJustifyH("CENTER")
    macroName:SetTextColor(unpack(Config.COLORS.TEXT))
    f.macroName = macroName

    local btnEnable = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnEnable:SetSize(220, 26)
    btnEnable:SetPoint("CENTER", f, "CENTER", 0, -12)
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
    btnDismiss:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
    btnDismiss:SetText(L.BTN_DISMISS)
    btnDismiss:SetScript("OnClick", function() UI.HideAlert() end)
    f.dismiss = btnDismiss

    f:Hide()
    UI._frame = f
    table.insert(UISpecialFrames, UI.FRAME_NAME)
    return f
end

-- ---------------------------------------------------------------------------
-- Settings window: trigger instances + macro picker.
-- ---------------------------------------------------------------------------

UI.CONFIG_NAME = "CombatLogReminderConfig"
UI._config = nil
UI._cfgRows = {}
UI._cfgChecks = {}
UI._cfgScroll = nil
UI._cfgChild = nil
UI._cfgEditName = "" -- macro selected for trigger editing ("" = auto rule)

-- (instanceType, localeKey) pairs in display order.
local TRIGGER_ROWS = {
    { "party", "TRIGGER_PARTY" },
    { "raid", "TRIGGER_RAID" },
    { "scenario", "TRIGGER_SCENARIO" },
    { "arena", "TRIGGER_ARENA" },
    { "pvp", "TRIGGER_PVP" },
}

local function sectionHeader(parent, y, labelText)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, y)
    fs:SetText(labelText)
    fs:SetTextColor(unpack(Config.COLORS.HEADER))
    return fs
end

local function makeCheck(parent, y, labelText, isChecked, onClick)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(22, 22)
    check:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, y)
    check:SetChecked(isChecked and true or false)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", check, "RIGHT", 4, 0)
    text:SetText(labelText)
    check:SetScript("OnClick", function(cb)
        onClick(cb:GetChecked() and true or false)
    end)
    return check
end

-- Display name for a rule key ("" = auto).
function UI.RuleDisplayName(name)
    if not name or name == "" then return L.CFG_MACRO_AUTO end
    return name
end

-- Short trigger summary for a rule, e.g. "D R" or "—" when inactive.
function UI.RuleSummary(name)
    local rule = Addon.Core.GetRule(name or "")
    local parts = {}
    local order = Config.INSTANCE_ORDER or { "party", "raid", "scenario", "arena", "pvp" }
    for _, key in ipairs(order) do
        if rule and rule[key] then
            parts[#parts + 1] = L["TR_SHORT_" .. key:upper()]
        end
    end
    if #parts == 0 then return "—" end
    return table.concat(parts, " ")
end

local function createMacroRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(Config.SETTINGS.ROW_H)
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(row)
    bg:SetColorTexture(1, 1, 1, 0.04)
    local sel = row:CreateTexture(nil, "ARTWORK")
    sel:SetAllPoints(row)
    sel:SetColorTexture(1, 0.82, 0, 0.25)
    sel:Hide()
    row.sel = sel
    local icon = row:CreateTexture(nil, "OVERLAY")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", row, "LEFT", 4, 0)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.icon = icon
    local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    name:SetJustifyH("LEFT")
    row.nameText = name
    local sum = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sum:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    sum:SetJustifyH("RIGHT")
    sum:SetTextColor(unpack(Config.COLORS.HEADER))
    row.sumText = sum
    row._macroName = ""
    row:SetScript("OnClick", function()
        -- Select the macro, then edit ITS triggers below.
        UI._cfgEditName = row._macroName or ""
        UI.RefreshConfig()
    end)
    return row
end

local function setupMacroRow(row, i, m)
    local RH = Config.SETTINGS.ROW_H
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", UI._cfgChild, "TOPLEFT", 0, -((i - 1) * RH))
    row:SetPoint("TOPRIGHT", UI._cfgChild, "TOPRIGHT", -2, -((i - 1) * RH))
    row:SetHeight(RH)
    if not m then
        row._macroName = ""
        row.icon:Hide()
        row.nameText:SetText(L.CFG_MACRO_AUTO)
    else
        row._macroName = m.name
        local label = m.name
        if m.perCharacter then label = label .. " " .. L.CFG_TAG_CHAR end
        row.nameText:SetText(label)
        if m.icon and pcall(row.icon.SetTexture, row.icon, m.icon) then
            row.icon:Show()
        else
            row.icon:Hide()
        end
    end
    row:Show()
end

function UI.RefreshMacroList()
    if not UI._cfgChild then return end
    local macros = Addon.Core.GetAllMacros()
    local needed = 1 + #macros
    for i = #UI._cfgRows + 1, needed do
        UI._cfgRows[i] = createMacroRow(UI._cfgChild)
    end
    setupMacroRow(UI._cfgRows[1], 1, nil) -- "Auto" row
    for i, m in ipairs(macros) do
        setupMacroRow(UI._cfgRows[1 + i], 1 + i, m)
    end
    for i = needed + 1, #UI._cfgRows do UI._cfgRows[i]:Hide() end
    -- Trigger summary per row; the edited macro is highlighted.
    local edited = UI._cfgEditName or ""
    for i = 1, needed do
        local row = UI._cfgRows[i]
        row.sumText:SetText(UI.RuleSummary(row._macroName))
        row.sel:SetShown((row._macroName or "") == edited)
    end
    UI._cfgChild:SetHeight(math.max(needed * Config.SETTINGS.ROW_H, 1))
end

function UI.BuildConfig()
    if UI._config then return UI._config end
    local S = Config.SETTINGS

    local f = CreateFrame("Frame", UI.CONFIG_NAME, UIParent, "BackdropTemplate")
    f:SetSize(S.WIDTH, S.HEIGHT)
    f:SetPoint("CENTER")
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
    title:SetPoint("TOP", f, "TOP", 0, -12)
    title:SetText(L.CFG_TITLE)

    local y = -40
    sectionHeader(f, y, L.CFG_TRIGGER)
    y = y - 20
    UI._cfgChecks = {}
    for _, trow in ipairs(TRIGGER_ROWS) do
        local key = trow[1]
        -- Checkboxes edit the triggers of the SELECTED macro (UI._cfgEditName).
        local editRule = Addon.Core.GetRule(UI._cfgEditName)
        local check = makeCheck(f, y, L[trow[2]],
            editRule and editRule[key],
            function(on)
                Addon.Core.SetRuleTrigger(UI._cfgEditName, key, on)
                UI.RefreshConfig()
            end)
        UI._cfgChecks[key] = check
        y = y - 24
    end

    y = y - 12
    sectionHeader(f, y, L.CFG_MACRO)
    y = y - 20
    local scroll = CreateFrame("ScrollFrame", "$parentScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 12, y)
    scroll:SetSize(S.WIDTH - 44, S.LIST_H)
    UI._cfgScroll = scroll
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(S.WIDTH - 44, 1)
    scroll:SetScrollChild(child)
    UI._cfgChild = child
    y = y - S.LIST_H - 12

    sectionHeader(f, y, L.CFG_OTHER)
    y = y - 20
    f.chkSound = makeCheck(f, y, L.CFG_SOUND, Addon.Core.IsSoundEnabled(),
        function(on) Addon.Core.SetSoundEnabled(on) end)
    y = y - 24
    f.chkHighlight = makeCheck(f, y, L.CFG_HIGHLIGHT, Addon.Core.IsHighlightEnabled(),
        function(on) Addon.Core.SetHighlightEnabled(on) end)

    local btnTest = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnTest:SetSize(150, 24)
    btnTest:SetPoint("BOTTOM", f, "BOTTOM", -80, 12)
    btnTest:SetText(L.BTN_TEST)
    btnTest:SetScript("OnClick", function()
        UI.ShowAlert(L.TEST_INSTANCE, Addon.Core.GetFirstActiveMacro())
    end)

    local btnClose = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnClose:SetSize(150, 24)
    btnClose:SetPoint("BOTTOM", f, "BOTTOM", 80, 12)
    btnClose:SetText(L.BTN_CLOSE)
    btnClose:SetScript("OnClick", function() UI.ToggleConfig(false) end)

    f:Hide()
    UI._config = f
    table.insert(UISpecialFrames, UI.CONFIG_NAME)
    return f
end

function UI.RefreshConfig()
    local f = UI.BuildConfig()
    local editRule = Addon.Core.GetRule(UI._cfgEditName)
    for key, check in pairs(UI._cfgChecks) do
        check:SetChecked(editRule and editRule[key] and true or false)
    end
    if f.chkSound then f.chkSound:SetChecked(Addon.Core.IsSoundEnabled()) end
    if f.chkHighlight then f.chkHighlight:SetChecked(Addon.Core.IsHighlightEnabled()) end
    UI.RefreshMacroList()
end

function UI.ToggleConfig(show)
    UI.BuildConfig()
    if show == nil then show = not UI._config:IsShown() end
    if show then
        UI.RefreshConfig()
        UI._config:Show()
    else
        UI._config:Hide()
    end
end
