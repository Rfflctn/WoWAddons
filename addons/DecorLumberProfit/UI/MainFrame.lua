-- UI/MainFrame.lua | DecorLumberProfit | Retail 12.1.0
-- Главное окно (Этап 8): каркас, кнопки, шапка таблицы, скролл. Рендер строк — TableView.

local UI = _G.DecorLumberProfitUI or {}
local L = DecorLumberProfitL10n.L
local TL = DecorLumberProfitL10n.TL

local FRAME_NAME = UI.FRAME_NAME

local function CreateMainFrame()
    local f = CreateFrame("Frame", FRAME_NAME, UIParent, "BackdropTemplate")
    f:SetSize(DecorLumberProfitConfig.UI.WIDTH, DecorLumberProfitConfig.UI.HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    -- Рамка окна
    f:SetBackdrop({
        edgeFile = "Interface\\DialogBox\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })
    -- Общий фон окна (с запасом под скроллбар и футер: иначе они вылазят за край)
    local windowBG = f:CreateTexture(nil, "BACKGROUND")
    windowBG:SetPoint("TOPLEFT", 5, -5)
    windowBG:SetPoint("BOTTOMRIGHT", -5, 3)
    windowBG:SetColorTexture(0.04, 0.04, 0.06, 0.95)
    -- Тонкая внутренняя линия под шапкой
    local headerLine = f:CreateTexture(nil, "BACKGROUND")
    headerLine:SetPoint("TOPLEFT", 14, -58)
    headerLine:SetPoint("TOPRIGHT", -14, -58)
    headerLine:SetHeight(1)
    headerLine:SetColorTexture(1, 0.82, 0, 0.25)
    UI._headerLine = headerLine
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    f:Hide()

    -- Ресайз окна (Этап 9): grip в правом нижнем углу, перераскладка — в OnMainFrameSizeChanged.
    -- Midnight: SetMinResize/SetMaxResize УДАЛЕНЫ → SetResizeBounds. Все вызовы за гардами:
    -- окно обязано открыться, даже если Blizzard снова поменяет API (баг 2.0.0: краш на SetMinResize).
    if f.SetResizable then f:SetResizable(true) end
    if f.SetResizeBounds then f:SetResizeBounds(700, 400, 1400, 900) end
    if f.StartSizing then
        local grip = CreateFrame("Button", nil, f)
        UI._resizeGrip = grip
        grip:SetSize(16, 16)
        grip:SetPoint("BOTTOMRIGHT", -4, 4)
        grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
        grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
        grip:SetScript("OnMouseDown", function(_, button)
            if button == "LeftButton" then f:StartSizing("BOTTOMRIGHT") end
        end)
        grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing() end)
    end
    f:SetScript("OnSizeChanged", function(self, w, h)
        UI.OnMainFrameSizeChanged(w, h)
    end)

    -- Заголовок
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    title:SetPoint("TOP", 0, -14)
    title:SetText(L.TITLE)

    -- Круглая иконка аддона слева в шапке (как у KeystoneLoot): портрет с золотой каймой.
    -- Клик — свернуть/развернуть (тот же UI.ToggleMinimized, тултип как у кнопки «–»).
    -- Кайма asset-free: сплошной золотой диск (SetColorTexture) под круглой иконкой
    -- (фирменная маска Blizzard TempPortraitAlphaMask), иконка 44px на диске 52px —
    -- ровная 4px кайма. Внешних кольцевых текстур и подсветки ховера нет специально:
    -- TrackingBorder на малом размере давал артефакты. Все вызовы за гардами:
    -- без масок — квадрат на квадрате (фолбэк) + WARN в Diag (п.6 AGENTS).
    local titleIcon = CreateFrame("Button", nil, f)
    titleIcon:SetSize(52, 52)
    titleIcon:SetPoint("TOPLEFT", 10, -8)
    titleIcon:RegisterForClicks("LeftButtonUp")
    local goldDisc = titleIcon:CreateTexture(nil, "BACKGROUND")
    goldDisc:SetSize(52, 52)
    goldDisc:SetPoint("CENTER", titleIcon, "CENTER", 0, 0)
    goldDisc:SetColorTexture(1, 0.82, 0, 1)
    local iconTex = titleIcon:CreateTexture(nil, "ARTWORK")
    iconTex:SetSize(44, 44)
    iconTex:SetPoint("CENTER", titleIcon, "CENTER", 0, 0)
    do
        local mc = DecorLumberProfitConfig.MINIMAP or {}
        iconTex:SetTexture(mc.ICON or mc.FALLBACK_ICON or 134400)
    end
    local function maskCircle(tex)
        if not (titleIcon.CreateMaskTexture and tex and tex.AddMaskTexture) then return false end
        local okM, mask = pcall(titleIcon.CreateMaskTexture, titleIcon)
        if not (okM and mask) then return false end
        local okT = pcall(mask.SetTexture, mask, "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        local okP = pcall(mask.SetAllPoints, mask, tex)
        local okA = pcall(tex.AddMaskTexture, tex, mask)
        return (okT and okP and okA) and true or false
    end
    if not (maskCircle(goldDisc) and maskCircle(iconTex)) then
        local DLP = _G.DecorLumberProfit
        if DLP and DLP.Log then DLP.Log("WARN", "MainFrame", "title icon mask unavailable, square fallback") end
    end
    titleIcon:SetScript("OnClick", function() UI.ToggleMinimized() end)
    titleIcon:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TITLE)
        if UI.IsMinimized and UI.IsMinimized() then
            GameTooltip:AddLine(L.TIP_EXPAND, 1, 1, 1)
        else
            GameTooltip:AddLine(L.TIP_MINIMIZE, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    titleIcon:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Кнопка закрытия (X)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)

    -- Кнопка «Свернуть» (слева от X, только значок без текста):
    -- минус = свернуть, плюс = развернуть. Тултип подсказывает действие.
    local minBtn = CreateFrame("Button", nil, f)
    minBtn:SetSize(24, 24)
    minBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
    minBtn:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-Up")
    minBtn:SetPushedTexture("Interface\\Buttons\\UI-MinusButton-Down")
    minBtn:SetHighlightTexture("Interface\\Buttons\\UI-MinusButton-Highlight")
    minBtn:SetScript("OnClick", function() UI.ToggleMinimized() end)
    minBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if UI.IsMinimized and UI.IsMinimized() then
            GameTooltip:SetText(L.TIP_EXPAND)
        else
            GameTooltip:SetText(L.TIP_MINIMIZE)
        end
        GameTooltip:Show()
    end)
    minBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    UI._minimizeBtn = minBtn

    -- Панель кнопок
    local btnRefresh = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnRefresh:SetSize(150, 22)
    btnRefresh:SetPoint("TOPLEFT", 68, -38)
    btnRefresh:SetText(L.BTN_REFRESH)
    btnRefresh:SetScript("OnClick", function() UI.RebuildRecipeList(true) end)
    btnRefresh:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TIP_REFRESH_TITLE)
        GameTooltip:AddLine(L.TIP_REFRESH_L1, 1, 1, 1)
        GameTooltip:AddLine(L.TIP_REFRESH_L2, 0.7, 0.7, 0.7)
        GameTooltip:AddLine(L.TIP_REFRESH_L3, 0.6, 0.9, 0.6)
        GameTooltip:Show()
    end)
    btnRefresh:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local btnAuction = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnAuction:SetSize(150, 22)
    btnAuction:SetPoint("LEFT", btnRefresh, "RIGHT", 8, 0)
    btnAuction:SetText(L.BTN_PRICES)
    UI.btnAuction = btnAuction
    btnAuction:SetScript("OnClick", function() UI.RequestAuctionUpdate() end)
    btnAuction:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TIP_PRICES_TITLE)
        GameTooltip:AddLine(L.TIP_PRICES_L1, 1, 1, 1)
        GameTooltip:AddLine(L.TIP_PRICES_L2, 0.7, 0.7, 0.7)
        GameTooltip:AddLine(L.TIP_PRICES_L3, 1, 0.6, 0.6)
        GameTooltip:Show()
    end)
    btnAuction:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local btnClearCache = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnClearCache:SetSize(110, 22)
    btnClearCache:SetPoint("LEFT", btnAuction, "RIGHT", 8, 0)
    btnClearCache:SetText(L.BTN_CLEAR_CACHE)
    btnClearCache:SetScript("OnClick", function()
        DecorLumberProfitPrices.ClearPriceCache()
        UI.SetStatus(L.PRINT_CACHE_RESET, 1, 0.6, 0.2)
        UI.RefreshTable()
    end)

    local btnClearTable = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnClearTable:SetSize(110, 22)
    btnClearTable:SetPoint("LEFT", btnClearCache, "RIGHT", 8, 0)
    btnClearTable:SetText(L.BTN_CLEAR_TABLE)
    btnClearTable:SetScript("OnClick", function()
        StaticPopup_Show("DECORLUMBERPROFIT_CLEAR_DB")
    end)
    btnClearTable:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TIP_CLEAR_TABLE_TITLE)
        GameTooltip:AddLine(L.TIP_CLEAR_TABLE_L1, 1, 1, 1)
        GameTooltip:AddLine(L.TIP_CLEAR_TABLE_L2, 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    btnClearTable:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local btnTop = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnTop:SetSize(120, 22)
    btnTop:SetPoint("TOPRIGHT", -18, -38)
    btnTop:SetText(L.BTN_TOP)
    UI.btnTop = btnTop
    btnTop:SetScript("OnClick", function() UI.ToggleTop() end)
    btnTop:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TIP_TOP_TITLE)
        GameTooltip:AddLine(L.TIP_TOP_L1, 1, 1, 1)
        GameTooltip:AddLine(L.TIP_TOP_L2, 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    btnTop:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Чекбокс «Скрыть неизученное» — в заголовке окна (слева, подпись справа от галочки;
    -- x=68: левее круглая иконка шапки 52px)
    local chkHide = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    chkHide:SetSize(24, 24)
    chkHide:SetPoint("TOPLEFT", 68, -10)
    if chkHide.Text then
        chkHide.Text:ClearAllPoints()
        chkHide.Text:SetPoint("LEFT", chkHide, "RIGHT", 2, 0)
        chkHide.Text:SetWordWrap(false)
        chkHide.Text:SetText(L.CHK_HIDE_UNLEARNED)
        chkHide.Text:SetFontObject("GameFontHighlightSmall")
    else
        local chkLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        chkLabel:SetPoint("LEFT", chkHide, "RIGHT", 2, 0)
        chkLabel:SetWordWrap(false)
        chkLabel:SetText(L.CHK_HIDE_UNLEARNED)
        UI._hideLabelFallback = chkLabel
    end
    chkHide:SetChecked(UI.hideUnlearned)
    chkHide:SetScript("OnClick", function(self)
        UI.SetHideUnlearned(self:GetChecked() and true or false)
    end)
    chkHide:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L.TIP_HIDE_UNLEARNED, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    chkHide:SetScript("OnLeave", function() GameTooltip:Hide() end)
    UI.chkHide = chkHide

    -- Кнопка «Столбцы» (футер, чтобы не теснить верхний тулбар): открывает панель с чекбоксами.
    local btnColumns = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnColumns:SetSize(110, 22)
    btnColumns:SetPoint("BOTTOMLEFT", 14, 6)
    btnColumns:SetText(L.BTN_COLUMNS)
    UI.btnColumns = btnColumns
    btnColumns:SetScript("OnClick", function() UI.ToggleColumnsPanel() end)
    btnColumns:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TIP_COLUMNS_TITLE)
        GameTooltip:AddLine(L.TIP_COLUMNS_L1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btnColumns:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Высота строк (футер, справа от «Столбцы»): подпись + степпер [-] значение [+].
    -- Дублирует /dlp rowheight: шаг 2, границы 16..32, персист в DB.settings.rowHeight.
    local rowsLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rowsLabel:SetPoint("LEFT", btnColumns, "RIGHT", 10, 0)
    rowsLabel:SetText(L.ROWS_LABEL)
    local btnRowMinus = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnRowMinus:SetSize(24, 22)
    btnRowMinus:SetPoint("LEFT", rowsLabel, "RIGHT", 4, 0)
    btnRowMinus:SetText("-")
    btnRowMinus:SetScript("OnClick", function() UI.SetRowHeight(UI.GetRowHeight() - 2) end)
    local rowVal = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rowVal:SetPoint("LEFT", btnRowMinus, "RIGHT", 4, 0)
    rowVal:SetSize(22, 22)
    rowVal:SetJustifyH("CENTER")
    UI._rowHeightLabel = rowVal
    local btnRowPlus = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnRowPlus:SetSize(24, 22)
    btnRowPlus:SetPoint("LEFT", rowVal, "RIGHT", 4, 0)
    btnRowPlus:SetText("+")
    btnRowPlus:SetScript("OnClick", function() UI.SetRowHeight(UI.GetRowHeight() + 2) end)
    local function RowStepperTip(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TIP_ROWHEIGHT_TITLE)
        GameTooltip:AddLine(L.TIP_ROWHEIGHT_L1, 1, 1, 1, true)
        GameTooltip:Show()
    end
    btnRowMinus:SetScript("OnEnter", RowStepperTip)
    btnRowMinus:SetScript("OnLeave", function() GameTooltip:Hide() end)
    btnRowPlus:SetScript("OnEnter", RowStepperTip)
    btnRowPlus:SetScript("OnLeave", function() GameTooltip:Hide() end)
    UI.RefreshRowHeightLabel()

    -- Статус
    local statusText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("TOPLEFT", 18, -62)
    statusText:SetPoint("TOPRIGHT", -34, -62)
    statusText:SetJustifyH("LEFT")
    statusText:SetHeight(24)
    statusText:SetWordWrap(true)
    statusText:SetText(L.ST_WELCOME)
    UI._statusText = statusText
    -- Точка-индикатор здоровья (Этап 9): цвет дублирует цвет статуса (см. UI.SetStatus)
    local healthDot = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    healthDot:SetPoint("TOPRIGHT", -18, -62)
    healthDot:SetSize(12, 24)
    healthDot:SetJustifyH("CENTER")
    healthDot:SetText("●")
    healthDot:SetTextColor(0.5, 0.5, 0.5)
    UI._healthDot = healthDot

    -- Заголовок таблицы
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", 14, -88)
    header:SetSize(DecorLumberProfitConfig.UI.WIDTH - 28, 20)
    -- Фон заголовка таблицы
    local headerBG = header:CreateTexture(nil, "BACKGROUND")
    headerBG:SetAllPoints()
    headerBG:SetColorTexture(0.12, 0.10, 0.05, 0.9)
    local labels = {
        recipe = L.HEAD_RECIPE,
        prof = L.HEAD_PROF_SHORT or L.HEAD_PROF,
        learned = L.HEAD_LEARNED,
        wood = L.HEAD_WOOD,
        sellPrice = L.HEAD_SELL,
        ahQty = L.HEAD_AHQTY,
        ahMineQty = L.HEAD_AH_MINE_QTY,
        woodQty = L.HEAD_WOODQTY,
        maxWoodPrice = L.HEAD_MAXPRICE,
        profit = L.HEAD_PROFIT,
    }
    local hints = {
        recipe = L.HINT_RECIPE,
        prof = L.HINT_PROF,
        learned = L.HINT_LEARNED,
        wood = L.HINT_WOOD,
        sellPrice = L.HINT_SELL,
        ahQty = L.HINT_AHQTY,
        ahMineQty = L.HINT_AH_MINE_QTY,
        woodQty = L.HINT_WOODQTY,
        maxWoodPrice = L.HINT_MAXPRICE,
        profit = L.HINT_PROFIT,
    }
    local x = 0
    UI.headerCells = {}
    UI.headerDividers = {}
    for _, c in ipairs(UI.COLUMNS) do
        local btn = CreateFrame("Button", nil, header)
        local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("LEFT", 2, 0)
        fs:SetPoint("RIGHT", -2, 0)
        -- Все заголовки по центру (п.2): выравнивание колонки (c.align)
        -- влияет только на ячейки строк, шапка всегда CENTER.
        fs:SetJustifyH("CENTER")
        fs:SetWordWrap(false)
        fs:SetText(labels[c.key])
        fs:SetTextColor(1, 0.82, 0)
        btn:RegisterForClicks("LeftButtonUp")
        local colKey = c.key
        btn:SetScript("OnClick", function()
            UI.OnHeaderClick(colKey)
        end)
        btn:SetScript("OnEnter", function(self)
            fs:SetTextColor(1, 1, 1)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(hints[colKey] or TL("HINT_SORT_GENERIC", labels[colKey]), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function()
            fs:SetTextColor(1, 0.82, 0)
            GameTooltip:Hide()
        end)
        table.insert(UI.headerCells, { key = c.key, text = labels[c.key], fs = fs, btn = btn })
        x = x + c.width
    end
    UI._headerFrame = header
    UI.LayoutHeaderCells()

    -- Скролл
    local scrollFrame = CreateFrame("ScrollFrame", FRAME_NAME .. "Scroll", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 14, -108)
    scrollFrame:SetPoint("BOTTOMRIGHT", -26, 28)
    local child = CreateFrame("Frame", nil, scrollFrame)
    child:SetSize(DecorLumberProfitConfig.UI.WIDTH - 30, 100)
    scrollFrame:SetScrollChild(child)
    UI._scrollFrame = scrollFrame
    UI._scrollChild = child
    -- Виртуализация (Этап 9): перерендер видимого окна при скролле
    scrollFrame:SetScript("OnVerticalScroll", function()
        UI.RenderVisibleRows()
    end)

    -- События фрейма
    f:SetScript("OnShow", function()
        -- Первый показ в сессии: поднимаем накопленную (общую) базу из SavedVariables.
        -- Флаг внутри LoadFromDB: повторяет, пока загрузка не даст строк
        -- (холодный кэш предметов паркует всё в pending).
        if not UI._loadedFromDB then
            UI.LoadFromDB()
        end
        if #UI._currentRecipes == 0 then
            UI.SetStatus(L.ST_TABLE_EMPTY_ONSHOW, 1, 0.82, 0)
        end
        UI.RefreshTable()
    end)

    -- Виджеты контента (прячутся при сворачивании; заголовок, chkHide, minBtn и close остаются)
    UI._contentWidgets = {
        btnRefresh, btnAuction, btnClearCache, btnClearTable, btnTop,
        statusText, healthDot, header, scrollFrame,
        btnColumns, rowsLabel, btnRowMinus, rowVal, btnRowPlus,
        UI._headerLine, UI._resizeGrip,
    }

    UI._mainFrame = f
    -- Панель чекбоксов — после шапки, чтобы подписи совпадали с заголовками
    UI.BuildColumnsPanel(f, btnColumns)
    return f
end

-- ==== Сворачивание окна (кнопка «–» слева от X) ====
-- Прячет контент, оставляя только заголовок + chkHide + кнопки свернуть/закрыть.
-- Высоту сохраняем и восстанавливаем; ресайз-границы на время сужаем по низу,
-- иначе SetHeight(62) упрётся в минимум 400. Все вызовы за гардами (п.6 AGENTS).
--
-- Верх фиксируем: окно создано с якорем CENTER, поэтому голое SetHeight двигает
-- и верхний край (кнопка «уезжает»). Перед ресайзом перепривязываем фрейм за
-- TOPLEFT в текущих координатах (GetLeft/GetTop) — тогда едет только низ.
-- GetLeft/GetTop могут вернуть nil (позиция ещё не зафиксирована) — тогда
-- молча откатываемся к обычному SetHeight без фиксации.
local function KeepTopHeight(frame, newH)
    if not (frame and frame.SetHeight and type(newH) == "number") then return false end
    local left, top
    if frame.GetLeft and frame.GetTop then
        local okL, l = pcall(frame.GetLeft, frame)
        local okT, t = pcall(frame.GetTop, frame)
        if okL and type(l) == "number" and okT and type(t) == "number" then
            left, top = l, t
        end
    end
    local parent = _G.UIParent
    if left and top and parent and frame.ClearAllPoints and frame.SetPoint then
        -- Приводим координаты к пространству parent (для детей UIParent обычно 1:1,
        -- поправка нужна лишь при расхождении effective scale).
        local k = 1
        if frame.GetEffectiveScale and parent.GetEffectiveScale then
            local okF, fs = pcall(frame.GetEffectiveScale, frame)
            local okP, ps = pcall(parent.GetEffectiveScale, parent)
            if okF and okP and type(fs) == "number" and type(ps) == "number"
                and fs ~= 0 and ps ~= 0 and fs ~= ps then
                k = fs / ps
            end
        end
        pcall(frame.ClearAllPoints, frame)
        pcall(frame.SetPoint, frame, "TOPLEFT", parent, "BOTTOMLEFT", left * k, top * k)
    end
    local ok = pcall(frame.SetHeight, frame, newH)
    return ok and true or false
end

function UI.IsMinimized()
    return UI._minimized and true or false
end

function UI.RefreshMinimizeButton()
    local b = UI._minimizeBtn
    if not (b and b.SetNormalTexture) then return end
    if UI.IsMinimized() then
        pcall(b.SetNormalTexture, b, "Interface\\Buttons\\UI-PlusButton-Up")
        if b.SetPushedTexture then pcall(b.SetPushedTexture, b, "Interface\\Buttons\\UI-PlusButton-Down") end
        if b.SetHighlightTexture then pcall(b.SetHighlightTexture, b, "Interface\\Buttons\\UI-PlusButton-Highlight") end
    else
        pcall(b.SetNormalTexture, b, "Interface\\Buttons\\UI-MinusButton-Up")
        if b.SetPushedTexture then pcall(b.SetPushedTexture, b, "Interface\\Buttons\\UI-MinusButton-Down") end
        if b.SetHighlightTexture then pcall(b.SetHighlightTexture, b, "Interface\\Buttons\\UI-MinusButton-Highlight") end
    end
end

function UI.SetMinimized(min)
    local f = UI._mainFrame
    if not f then return false end
    min = min and true or false
    if UI.IsMinimized() == min then return true end
    UI._minimized = min
    if UI._contentWidgets then
        for _, w in ipairs(UI._contentWidgets) do
            if w then
                if min then
                    if w.Hide then pcall(w.Hide, w) end
                else
                    if w.Show then pcall(w.Show, w) end
                end
            end
        end
    end
    -- Панель «Столбцы» при сворачивании всегда прячем (на разворачивании не возвращаем —
    -- пользователь откроет сам; иначе она всплывёт без спроса).
    if min and UI._columnsPanel and UI._columnsPanel.Hide then
        pcall(UI._columnsPanel.Hide, UI._columnsPanel)
    end
    if min then
        if f.GetHeight and f.SetHeight then
            local ok, h = pcall(f.GetHeight, f)
            if ok and type(h) == "number" and h > 120 then UI._savedHeight = h end
        end
        if f.SetResizeBounds then pcall(f.SetResizeBounds, f, 700, 60, 1400, 900) end
        KeepTopHeight(f, 62)
    else
        -- Сначала высота (границы ещё ослаблены, клампа нет), затем строгие границы.
        local cfg = _G.DecorLumberProfitConfig
        local defH = (cfg and cfg.UI and cfg.UI.HEIGHT) or 550
        KeepTopHeight(f, UI._savedHeight or defH)
        if f.SetResizeBounds then pcall(f.SetResizeBounds, f, 700, 400, 1400, 900) end
        UI._savedHeight = nil
    end
    UI.RefreshMinimizeButton()
    if not min then UI.RefreshTable() end
    return true
end

function UI.ToggleMinimized()
    return UI.SetMinimized(not UI.IsMinimized())
end

-- Перераскладка шапки под текущие ширины колонок (Этап 9: ресайз)
-- Учитывает видимость (панель «Столбцы»): скрытые кнопки прячем, видимые сдвигаем влево.
-- Вертикальные разделители между видимыми колонками (п.3): 1px линии в цвет
-- подчёркивания шапки; позиции пересчитываются здесь же (ресайз/скрытие колонок).
function UI.LayoutHeaderCells()
    if not UI.headerCells then return end
    local byKey = {}
    for _, cell in ipairs(UI.headerCells) do byKey[cell.key] = cell end
    local x = 0
    local bounds = {} -- x-координаты левых границ видимых колонок (для разделителей)
    for _, c in ipairs(UI.COLUMNS) do
        local cell = byKey[c.key]
        if cell then
            if UI.IsColumnVisible and not UI.IsColumnVisible(c.key) then
                if cell.btn and cell.btn.Hide then pcall(cell.btn.Hide, cell.btn) end
            else
                local w = UI.ColWidth(c.key, 100)
                if cell.btn then
                    if cell.btn.Show then pcall(cell.btn.Show, cell.btn) end
                    cell.btn:SetSize(w, 20)
                    cell.btn:ClearAllPoints()
                    cell.btn:SetPoint("LEFT", x, 0)
                end
                bounds[#bounds + 1] = x
                x = x + w
            end
        end
    end
    if UI._headerFrame then UI._headerFrame:SetSize(math.max(x, 1), 20) end
    -- Разделители: на каждой границе кроме самой левой (bounds[2..N]).
    UI.headerDividers = UI.headerDividers or {}
    local header = UI._headerFrame
    local need = math.max(#bounds - 1, 0)
    for i = 1, need do
        local div = UI.headerDividers[i]
        if not div and header and header.CreateTexture then
            local ok, tex = pcall(header.CreateTexture, header, nil, "OVERLAY")
            if ok then div = tex end
            UI.headerDividers[i] = div
        end
        if div and div.SetSize then
            if div.SetColorTexture then
                pcall(div.SetColorTexture, div, 1, 0.82, 0, 0.22)
            end
            pcall(div.SetSize, div, 1, 20)
            if div.ClearAllPoints and div.SetPoint then
                pcall(div.ClearAllPoints, div)
                pcall(div.SetPoint, div, "LEFT", bounds[i + 1] or 0, 0)
            end
            if div.Show then pcall(div.Show, div) end
        end
    end
    for i = need + 1, #UI.headerDividers do
        local div = UI.headerDividers[i]
        if div and div.Hide then pcall(div.Hide, div) end
    end
    UI.UpdateHeaderArrows()
end

-- Панель «Столбцы»: чекбокс на каждую колонку + кнопка «Показать все».
-- Создаётся один раз как child главного окна (прячется вместе с ним).
function UI.BuildColumnsPanel(parent, anchorBtn)
    if UI._columnsPanel then return UI._columnsPanel end
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    if panel.SetBackdrop then
        panel:SetBackdrop({
            edgeFile = "Interface\\DialogBox\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
    end
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 4, -4)
    bg:SetPoint("BOTTOMRIGHT", -4, 4)
    bg:SetColorTexture(0, 0, 0, 0.9)
    if panel.SetFrameStrata then panel:SetFrameStrata("DIALOG") end
    if panel.SetFrameLevel then panel:SetFrameLevel(50) end
    local cols = UI.COLUMNS or {}
    local rowH = 20
    local padTop, padBottom = 28, 34
    panel:SetSize(220, padTop + #cols * rowH + padBottom)
    if anchorBtn then
        panel:SetPoint("BOTTOMLEFT", anchorBtn, "TOPLEFT", 0, 4)
    else
        panel:SetPoint("BOTTOMLEFT", 14, 32)
    end
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText(L.TIP_COLUMNS_TITLE)
    if title.SetTextColor then title:SetTextColor(1, 0.82, 0) end
    UI._colChecks = {}
    local y = -padTop + 4
    -- Подписи чекбоксов = тексты шапки (локализованы, единый источник — HEAD-ключи локалeй).
    local colNames = {
        recipe = L.HEAD_RECIPE,
        prof = L.HEAD_PROF,
        learned = L.HEAD_LEARNED,
        wood = L.HEAD_WOOD,
        sellPrice = L.HEAD_SELL,
        ahQty = L.HEAD_AHQTY,
        ahMineQty = L.HEAD_AH_MINE_QTY,
        woodQty = L.HEAD_WOODQTY,
        maxWoodPrice = L.HEAD_MAXPRICE,
        profit = L.HEAD_PROFIT,
    }
    for _, c in ipairs(cols) do
        local colKey = c.key
        local chk = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        chk:SetSize(20, 20)
        chk:SetPoint("TOPLEFT", 8, y)
        -- Подпись: текст заголовка колонки (Midnight: Text может отсутствовать — фолбэк FontString)
        local labelText = colNames[colKey] or colKey
        if chk.Text then
            chk.Text:ClearAllPoints()
            chk.Text:SetPoint("LEFT", chk, "RIGHT", 2, 0)
            chk.Text:SetWordWrap(false)
            chk.Text:SetText(labelText)
            if chk.Text.SetFontObject then chk.Text:SetFontObject("GameFontHighlightSmall") end
        else
            local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fs:SetPoint("LEFT", chk, "RIGHT", 2, 0)
            fs:SetWordWrap(false)
            fs:SetText(labelText)
            chk._label = fs
        end
        chk._colKey = colKey
        chk:SetScript("OnClick", function(self)
            local want = self:GetChecked() and true or false
            -- SetColumnVisible сам откатит чекбокс через RefreshColumnsPanel при отказе
            UI.SetColumnVisible(colKey, want)
        end)
        UI._colChecks[colKey] = chk
        y = y - rowH
    end
    local btnAll = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnAll:SetSize(120, 20)
    btnAll:SetPoint("BOTTOMLEFT", 10, 8)
    btnAll:SetText(L.BTN_SHOW_ALL_COLUMNS)
    btnAll:SetScript("OnClick", function() UI.ResetColumns() end)
    panel:Hide()
    UI._columnsPanel = panel
    UI.RefreshColumnsPanel()
    return panel
end

-- Синхронизирует галочки панели с UI._hiddenColumns (после toggle/reset/load).
function UI.RefreshColumnsPanel()
    if not UI._colChecks then return end
    for key, chk in pairs(UI._colChecks) do
        local vis = true
        if UI.IsColumnVisible then vis = UI.IsColumnVisible(key) end
        if chk.SetChecked then
            -- SetChecked без срабатывания OnClick (сухой сеттер)
            pcall(chk.SetChecked, chk, vis)
        end
    end
end

function UI.ToggleColumnsPanel()
    local p = UI._columnsPanel
    if not p then
        if UI._mainFrame and UI.btnColumns then
            p = UI.BuildColumnsPanel(UI._mainFrame, UI.btnColumns)
        else
            return
        end
    end
    -- Show/Hide за гардами (Midnight-совместимость: окно обязано открыться при любом API)
    local shown = false
    if p.IsShown then
        local ok, v = pcall(p.IsShown, p)
        if ok then shown = v end
    end
    if shown then
        if p.Hide then pcall(p.Hide, p) end
    else
        UI.RefreshColumnsPanel()
        if p.Show then pcall(p.Show, p) end
    end
end
-- Ресайз главного окна (Этап 9): масштаб колонок + снос пула строк + перерендер.
-- Троттлинг: реагируем только на сдвиг ширины ≥20px (OnSizeChanged сыплет на каждый пиксель).
function UI.OnMainFrameSizeChanged(w, h)
    if not UI._mainFrame then return end
    if type(w) ~= "number" or w <= 0 then return end
    if UI._lastLayoutW and math.abs(w - UI._lastLayoutW) < 20 then return end
    UI._lastLayoutW = w
    local base = UI.BASE_WIDTH or 950
    UI._colScale = math.max(0.6, math.min(1.5, w / base))
    UI.LayoutColumns()
    UI.LayoutHeaderCells()
    for _, row in ipairs(UI._rows) do row:Hide() end
    table.wipe(UI._rows) -- пул пересоздастся под новые ширины
    local sf = UI._scrollFrame
    if sf then sf:SetVerticalScroll(0) end
    UI._lastRowCount = nil
    UI.RefreshTable()
end

function UI.Toggle()
    if not UI._mainFrame then CreateMainFrame() end
    if UI._mainFrame:IsShown() then UI._mainFrame:Hide() else UI._mainFrame:Show() end
end

function UI.Show()
    if not UI._mainFrame then CreateMainFrame() end
    UI._mainFrame:Show()
end

function UI.Hide()
    if UI._mainFrame then UI._mainFrame:Hide() end
end
