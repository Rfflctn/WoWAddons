-- UI.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Adds the Auctionator "Доход" value to every row of the professions recipe list.
-- The recipe list rows are ordinary (not secure) frames, so hooking their Init is safe:
-- Blizzard calls it every time a row is (re)used while scrolling.

local Addon = _G.ProfessionsProfit
local UI = {}
Addon.UI = UI

local Config = Addon.Config
local Core = Addon.Core
local L = _G.ProfessionsProfitL10n and _G.ProfessionsProfitL10n.L or setmetatable({}, { __index = function(_, key) return tostring(key) end })

UI._hooked = false
UI._tooltipHooked = false
UI._profChangedHooked = false
UI._refreshQueued = false
UI._rowCount = 0
UI._polling = false
-- Weak registry: every row that went through Init at least once.
UI._rows = setmetatable({}, { __mode = "k" })
-- Last few tooltip items we tried to price: { itemID, spell, reason } (newest first).
UI._tooltipLog = {}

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
    -- Give the whole row back to the recipe name: 0 means "auto width" for a
    -- FontString, so a previously clamped caption is not left truncated.
    local name = button and button.Label
    if type(name) == "table" then name:SetWidth(0) end
end

-- Keep the recipe name from sliding under our value: Blizzard already clamps
-- Label width for the craftable Count, we only shrink it further. The gap is a
-- little wider than the label offset so the last letters never touch the number.
local function fitLabel(button, label)
    if type(label) ~= "table" then return end
    local width = button:GetWidth()
    local labelWidth = label:GetStringWidth()
    if type(width) ~= "number" or width <= 0 then return end
    if type(labelWidth) ~= "number" or labelWidth <= 0 then return end

    local name = button.Label
    if type(name) ~= "table" then return end

    local countWidth = 0
    local count = button.Count
    if type(count) == "table" and count:IsShown() then
        local textWidth = count:GetStringWidth()
        if type(textWidth) == "number" then countWidth = textWidth end
    end

    local maxWidth
    local labelLeft = Addon.SafeCall(label.GetLeft, label)
    local nameLeft = Addon.SafeCall(name.GetLeft, name)
    if type(labelLeft) == "number" and type(nameLeft) == "number" then
        -- Screen coordinates account for the recipe name's indent (icon space)
        -- and for the craftable Count sitting between the name and our value.
        maxWidth = labelLeft - nameLeft - countWidth - 8
    else
        maxWidth = width - labelWidth - countWidth - math.abs(Config.LABEL_X) - 8
    end
    if maxWidth > 0 then
        -- Always apply: Blizzard resets the width when a pooled row is reused,
        -- and a single line must be cut with "..." instead of running under us.
        if type(name.SetWordWrap) == "function" then name:SetWordWrap(false) end
        name:SetWidth(maxWidth)
    end
end

-- Blizzard rewrites the row name after our update (row reuse, list refresh).
-- Re-clamp right after that so the name never overlaps the value.
local function hookRowName(button)
    if type(button) ~= "table" or button.ProfessionsProfit_NameHooked then return end
    local name = button.Label
    if type(name) ~= "table" then return end
    button.ProfessionsProfit_NameHooked = true

    local refit = function()
        local label = button.ProfessionsProfit_Label
        if type(label) == "table" and Addon.SafeCall(label.IsShown, label) then
            fitLabel(button, label)
        end
    end
    for _, method in ipairs({ "SetText", "SetFormattedText" }) do
        if type(name[method]) == "function" then
            pcall(hooksecurefunc, name, method, refit)
        end
    end
end

function UI.UpdateRow(button)
    if type(button) ~= "table" then return end
    if not Addon.IsEnabled() then hideRow(button); return end

    local recipeID = button.ProfessionsProfit_RecipeID
    if type(recipeID) ~= "number" then hideRow(button); return end

    local result = Core.GetProfit(recipeID)
    button.ProfessionsProfit_HasValue = result ~= nil
    if not result then hideRow(button); return end
    -- 0 = no threshold: negative values stay visible (red) so the user can see
    -- which recipe loses the least.
    if not Addon.PassesProfitFilter(result.value) then hideRow(button); return end

    local label = ensureLabel(button)
    label:SetText(Addon.FormatProfit(result.value, result.partial))
    local color
    if result.value < 0 then
        color = Config.COLOR_LOSS
    elseif result.partial then
        color = Config.COLOR_PARTIAL
    else
        color = Config.COLOR_PROFIT
    end
    label:SetVertexColor(color[1], color[2], color[3])
    label:Show()
    fitLabel(button, label)

    -- Widths can be 0 on the very first draw of a pooled row: refit once the
    -- row has its final layout (same frame, after Blizzard's own sizing).
    hookRowName(button)
    if type(_G.C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0, function()
            if type(button) == "table" then
                local delayed = button.ProfessionsProfit_Label
                if type(delayed) == "table" and Addon.SafeCall(delayed.IsShown, delayed) then
                    fitLabel(button, delayed)
                end
            end
        end)
    end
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
    UI._rows[button] = true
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

-- ==== List internals diagnostics ("/pp explore") ====

local INTERESTING = {
    "Insert", "Remove", "Child", "Root", "Node", "Parent",
    "Expand", "Collapse", "Element", "Data", "Size", "View",
}

local function dumpMatching(label, object, patterns, perLine)
    local kind = type(object)
    if kind ~= "table" then
        Addon.Log("INFO", "%s: %s", label, kind)
        return
    end

    local names = {}
    for key in pairs(object) do
        local name = tostring(key)
        for _, pattern in ipairs(patterns) do
            if pattern == "" or name:find(pattern) then
                table.insert(names, name)
                break
            end
        end
    end
    table.sort(names)

    Addon.Log("INFO", "%s: %d matches", label, #names)
    local chunk = {}
    for _, name in ipairs(names) do
        table.insert(chunk, name)
        if #chunk >= (perLine or 10) then
            Addon.Log("INFO", "  %s", table.concat(chunk, ", "))
            chunk = {}
        end
    end
    if #chunk > 0 then
        Addon.Log("INFO", "  %s", table.concat(chunk, ", "))
    end
end

-- Dumps what the Blizzard recipe list exposes (tree view, data provider, node
-- shape). Needed to research how to inject a custom section; safe to run anytime.
function UI.DumpRecipeListStructure()
    local page = _G.ProfessionsFrame and _G.ProfessionsFrame.CraftingPage
    local list = page and page.RecipeList
    local scrollBox = list and list.ScrollBox
    Addon.Log("INFO", "Page/list/scrollBox: %s / %s / %s",
        type(page), type(list), type(scrollBox))

    local provider
    if type(scrollBox) == "table" and type(scrollBox.GetDataProvider) == "function" then
        provider = Addon.SafeCall(scrollBox.GetDataProvider, scrollBox)
    end
    Addon.Log("INFO", "provider type: %s, same as scrollBox: %s",
        type(provider), tostring(provider == scrollBox))
    dumpMatching("Provider", provider, INTERESTING, 10)
    if type(provider) == "table" and type(provider.GetSize) == "function" then
        Addon.Log("INFO", "provider size: %s", tostring(Addon.SafeCall(provider.GetSize, provider)))
    end

    -- Element data shapes, including the "Favorites" header entry.
    local samples = {}
    local forEach = type(scrollBox) == "table" and scrollBox.ForEachElementData or nil
    if type(forEach) == "function" then
        local ok = pcall(forEach, scrollBox, function(data)
            if #samples < 4 then table.insert(samples, data) end
        end)
        Addon.Log("INFO", "element data sampled: %d (%s)", #samples, tostring(ok))
        for index, data in ipairs(samples) do
            dumpMatching("Element " .. index, data, { "" }, 8)
            local info = type(data) == "table" and data.recipeInfo or nil
            if type(info) == "table" then
                Addon.Log("INFO", "  element %d recipeID: %s, name: %s",
                    index, tostring(info.recipeID), tostring(info.name))
            end
        end
    end
    local view
    if type(scrollBox) == "table" and type(scrollBox.GetView) == "function" then
        view = Addon.SafeCall(scrollBox.GetView, scrollBox)
    end
    Addon.Log("INFO", "view type: %s", type(view))
    dumpMatching("View", view, INTERESTING, 10)

    -- A visible row: its node/data shape is what a custom section must produce.
    for button in pairs(UI._rows) do
        if type(button) == "table" and button:IsShown() then
            local getElementData = button.GetElementData
            local node = type(getElementData) == "function"
                and Addon.SafeCall(getElementData, button) or nil
            Addon.Log("INFO", "node type: %s, GetData: %s",
                type(node), type(type(node) == "table" and node.GetData or nil))
            dumpMatching("Node", node, INTERESTING, 10)

            local getData = type(node) == "table" and node.GetData or nil
            local data = type(getData) == "function" and Addon.SafeCall(getData, node) or nil
            dumpMatching("NodeData", data, { "" }, 8)
            if type(data) == "table" and type(data.recipeInfo) == "table" then
                dumpMatching("recipeInfo", data.recipeInfo, { "" }, 8)
            end
            break
        end
    end

    Addon.Log("INFO", "favorites header const: %s",
        tostring(_G.PROFESSIONS_FAVORITES or "?"))
end

-- ==== "Profitable" section in the recipe list ====

local ADV_FLAG = "__professionsProfitGroup"

local function nodeChildren(node, out)
    out = out or {}
    local getNodes = node and node.GetNodes
    if type(getNodes) ~= "function" then return out end
    local children = Addon.SafeCall(getNodes, node)
    if type(children) ~= "table" then return out end
    for _, child in ipairs(children) do
        table.insert(out, child)
        nodeChildren(child, out)
    end
    return out
end

local function nodeData(node)
    local getData = node and node.GetData
    if type(getData) ~= "function" then return nil end
    return Addon.SafeCall(getData, node)
end

local function childCount(node)
    local getNodes = node and node.GetNodes
    if type(getNodes) ~= "function" then return -1 end
    local children = Addon.SafeCall(getNodes, node)
    return type(children) == "table" and #children or -1
end

-- The tree API is not documented: insert *data* (the provider builds nodes from
-- it), try the plausible argument orders and verify by the child count. Every
-- attempt is guarded: a bad element makes the scroll view throw on recalculation.
local function insertChild(parent, payload, index)
    if type(parent) ~= "table" or type(payload) ~= "table" then return false end

    local before = childCount(parent)
    local attempts = {
        function() return parent:Insert(payload, index) end,
        function() return parent:Insert(index, payload) end,
        function() return parent:Insert(payload) end,
        function() return parent:InsertAtIndex(payload, index) end,
        function() return parent:InsertAtIndex(index, payload) end,
    }
    for _, attempt in ipairs(attempts) do
        local ok = pcall(attempt)
        if ok and childCount(parent) > before then return true end
    end
    return false
end

local function removeNode(provider, node, root)
    if type(node) ~= "table" then return false end

    -- pcall success is not proof: some methods exist but only detach the visual
    -- node, leaving the data provider entry in place (the row comes back on the
    -- next layout). Verify against the live tree instead.
    local function gone()
        if type(root) ~= "table" then return true end
        for _, child in ipairs(nodeChildren(root)) do
            if child == node then return false end
        end
        return true
    end

    -- Only node-scoped removal: provider:Remove(node) may be interpreted as an
    -- index and delete a category instead of our group on this client.
    local attempts = {
        function() return node:Remove() end,
        function() return node:RemoveFromParent() end,
    }
    for _, attempt in ipairs(attempts) do
        if pcall(attempt) and gone() then return true end
    end
    return false
end

local function findAdvGroup(root)
    for _, node in ipairs(nodeChildren(root)) do
        local data = nodeData(node)
        if type(data) == "table" and data[ADV_FLAG] then return node end
    end
    return nil
end

local function listProvider()
    local scrollBox = UI.GetRecipeScrollBox()
    if type(scrollBox) ~= "table" then return nil, nil end
    local getProvider = scrollBox.GetDataProvider
    if type(getProvider) ~= "function" then return nil, nil end
    local provider = Addon.SafeCall(getProvider, scrollBox)
    if type(provider) ~= "table" then return nil, nil end
    local getRoot = provider.GetRootNode
    if type(getRoot) ~= "function" then return nil, nil end
    local root = Addon.SafeCall(getRoot, provider)
    if type(root) ~= "table" then return nil, nil end
    return scrollBox, provider, root
end

-- Walks the tree and collects every distinct recipe once: the same recipe can be
-- listed under a category and again under "Favorites". Our own section is skipped
-- entirely so a rebuild never feeds on its previous rows.
local function collectEntries(node, out, seen, minProfit)
    local getNodes = node and node.GetNodes
    if type(getNodes) ~= "function" then return end
    local children = Addon.SafeCall(getNodes, node)
    if type(children) ~= "table" then return end

    for _, child in ipairs(children) do
        local data = nodeData(child)
        if not (type(data) == "table" and data[ADV_FLAG]) then
            local info = type(data) == "table" and data.recipeInfo or nil
            local recipeID = type(info) == "table" and info.recipeID or nil
            if type(recipeID) == "number" and not seen[recipeID] then
                seen[recipeID] = true
                local details = Core.GetProfit(recipeID)
                if details and details.value >= minProfit then
                    table.insert(out, { info = info, value = details.value })
                end
            end
            collectEntries(child, out, seen, minProfit)
        end
    end
end

-- The "Profitable" section never lists losses, even when the minimum-profit
-- filter is 0 (which shows negative rows in the normal recipe tree).
local function advMinProfit()
    local minProfit = Addon.GetMinProfit()
    if type(minProfit) ~= "number" or minProfit < 0 then return 0 end
    return minProfit
end

local function advEntries(root)
    local entries = {}
    collectEntries(root, entries, {}, advMinProfit())
    table.sort(entries, function(left, right) return left.value > right.value end)
    return entries
end

-- Rebuilds the "Profitable" group above every other section.
-- Returns ok, countOrReason. Any failure (including a broken scroll view) is
-- caught and the group is removed again, so the addon never leaves a corrupted
-- recipe list behind.
function UI.RebuildProfitableSection()
    local scrollBox, provider, root = listProvider()
    if not scrollBox then return false, "no list" end

    UI._advStats = UI._advStats or {}
    UI._advStats.builds = (UI._advStats.builds or 0) + 1

    local existing = findAdvGroup(root)
    if existing then removeNode(provider, existing, root) end

    local entries = advEntries(root)
    if #entries == 0 then return true, 0 end

    local groupData = {
        group = 1,
        categoryInfo = {
            categoryId = -1,
            group = 1,
            uiOrder = -1,
            recipes = {},
            name = L.ADV_SECTION,
        },
        [ADV_FLAG] = true,
    }

    local ok, err = pcall(function()
        if not insertChild(root, groupData, 1) then
            error("group insert failed", 0)
        end
        local groupNode = findAdvGroup(root)
        if not groupNode then
            error("group node not found", 0)
        end
        for index, entry in ipairs(entries) do
            insertChild(groupNode, { order = index, recipeInfo = entry.info }, index)
        end
    end)

    if not ok then
        local broken = findAdvGroup(root)
        if broken then removeNode(provider, broken, root) end
        return false, tostring(err)
    end

    return true, #entries
end

-- Called from the poll tick and when the profession window opens.
-- Rebuilds only when the section is missing (or forced): the rows update their
-- own numbers through the usual row hook, so price changes do not need a rebuild.
function UI.EnsureProfitableSection(force)
    if not Addon.IsAdvEnabled() then return end
    local scrollBox, provider, root = listProvider()
    if not scrollBox then return end
    if type(scrollBox.IsShown) == "function" and not scrollBox:IsShown() then return end

    local now = type(_G.GetTime) == "function" and GetTime() or 0
    if not force then
        if UI._advRetryAt and now < UI._advRetryAt then return end
        -- Blizzard rebuilds the list in bursts; do not fight it frame by frame.
        if UI._advLastBuild and (now - UI._advLastBuild) < 0.2 then return end
    end

    local exists = findAdvGroup(root) ~= nil
    if not force and exists then return end

    local ok = UI.RebuildProfitableSection(force)
    UI._advLastBuild = now
    if not ok then
        -- Do not hammer the list when the API refuses: retry in a few seconds.
        UI._advRetryAt = now + 5
    end
end

-- The recipe tree is rebuilt on search/filter/profession changes and drops our
-- group. Re-insert synchronously right after the rebuild (a deferred call shows
-- as a visible flicker), guarded against re-entrancy.
function UI.TryHookProfitableSection()
    if UI._advHooked then return true end
    local scrollBox = UI.GetRecipeScrollBox()
    if type(scrollBox) ~= "table" then return false end

    local function afterRebuild()
        if not Addon.IsAdvEnabled() then return end
        if UI._advBusy then return end
        UI._advBusy = true
        pcall(UI.EnsureProfitableSection)
        UI._advBusy = false
    end

    local stats = UI._advStats or {}
    UI._advStats = stats

    local hooked = false
    for _, method in ipairs({ "FullUpdate", "FlushDataProvider", "SetDataProvider" }) do
        if type(scrollBox[method]) == "function" then
            local key = method
            local ok = pcall(hooksecurefunc, scrollBox, method, function()
                stats[key] = (stats[key] or 0) + 1
                afterRebuild()
            end)
            if ok then hooked = true end
        end
    end
    UI._advHooked = hooked
    return hooked
end

function UI.GetAdvStats()
    return UI._advStats or {}
end

function UI.RemoveProfitableSection()
    local _, provider, root = listProvider()
    if not root then return false end
    local existing = findAdvGroup(root)
    UI._advLastBuild = nil
    UI._advRetryAt = nil
    if not existing then return true end

    -- No forced list refresh here: the data provider notifies the scroll box
    -- itself (the same way an insert shows the group immediately), while
    -- FullUpdate/FlushDataProvider proved destructive on this client.
    local removed = removeNode(provider, existing, root)
    local _, _, freshRoot = listProvider()
    local stillThere = type(freshRoot) == "table" and findAdvGroup(freshRoot) ~= nil
    if stillThere and not removed then
        Addon.Log("WARN", "profitable section: node removal failed")
    end
    return removed or not stillThere
end

-- ==== Minimum-profit filter box (top of the recipe list) ====

local function formatGold(copper)
    local gold = (tonumber(copper) or 0) / 10000
    if gold == math.floor(gold) then return tostring(math.floor(gold)) end
    local text = string.format("%.2f", gold)
    text = text:gsub("0+$", ""):gsub("%.$", "")
    return text
end

function UI.SyncFilterBox()
    if UI._filterBox then
        UI._filterBox:SetText(formatGold(Addon.GetMinProfit()))
    end
end

-- Each profession keeps its own minimum profit: 10s in Blacksmithing, 2s in
-- Cooking. Re-sync the box and the rows when the crafting page switches.
function UI.HookProfessionChanged()
    if UI._profChangedHooked then return true end
    local page = _G.ProfessionsFrame and _G.ProfessionsFrame.CraftingPage
    local list = page and page.RecipeList
    if type(list) ~= "table" or type(list.ProfessionChanged) ~= "function" then
        return false
    end

    local ok = pcall(hooksecurefunc, list, "ProfessionChanged", function()
        -- Only the filter value belongs to the profession: the recipe rows are
        -- rebuilt by Blizzard anyway, and touching them here provokes extra list
        -- rebuilds (and makes the "Profitable" section flicker).
        UI.SyncFilterBox()
        UI.EnsureAdvCheck()
    end)
    UI._profChangedHooked = ok
    return ok
end

function UI.ApplyFilterBox(text)
    local raw = tostring(text or "")
    raw = raw:gsub(",", ".")
    local value = tonumber(raw)
    local copper = 0
    if value and value > 0 then copper = math.floor(value * 10000 + 0.5) end
    Addon.SetMinProfit(copper)
    UI.SyncFilterBox()
    UI.RefreshVisibleRows()
    UI.EnsureProfitableSection(true)
    return copper
end

-- Keeps the header row of the recipe list balanced: search box on the left, our
-- minimum-profit field, Blizzard's "Filter" dropdown and (once created) the
-- "Profitable" toggle at the right end. Called whenever a part is added.
function UI.FitFilterRow()
    local page = _G.ProfessionsFrame and _G.ProfessionsFrame.CraftingPage
    local list = page and page.RecipeList
    local search = list and list.SearchBox
    if type(list) ~= "table" or type(search) ~= "table" then return false end

    search:ClearAllPoints()
    search:SetPoint("TOPLEFT", list, "TOPLEFT", 13, -8)
    if type(UI._filterBox) == "table" then
        search:SetPoint("RIGHT", UI._filterBox, "LEFT", -4, 0)
    else
        search:SetPoint("RIGHT", list, "RIGHT", -8, 0)
    end
    return true
end

function UI.EnsureFilterBox()
    if UI._filterBox then
        UI.SyncFilterBox()
        return UI._filterBox
    end

    local page = _G.ProfessionsFrame and _G.ProfessionsFrame.CraftingPage
    local list = page and page.RecipeList
    if type(list) ~= "table" then return nil end
    local search = list.SearchBox
    if type(search) ~= "table" then return nil end

    local box = CreateFrame("EditBox", "ProfessionsProfitMinBox", list, "InputBoxTemplate")
    box:SetSize(52, 18)
    box:SetAutoFocus(false)
    box:SetMaxLetters(7)
    box:SetJustifyH("CENTER")

    local filter = list.FilterDropdown
    if type(filter) == "table" then
        box:SetPoint("RIGHT", filter, "LEFT", -4, 0)
    else
        box:SetPoint("TOPRIGHT", list, "TOPRIGHT", -8, -9)
    end

    box:SetScript("OnEnterPressed", function(self)
        UI.ApplyFilterBox(self:GetText())
        self:ClearFocus()
    end)
    box:SetScript("OnEscapePressed", function(self)
        UI.SyncFilterBox()
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        UI.ApplyFilterBox(self:GetText())
    end)
    box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.FILTER_TITLE, 1, 1, 1)
        GameTooltip:AddLine(L.FILTER_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip_Hide() end)

    box:SetText(formatGold(Addon.GetMinProfit()))
    UI._filterBox = box
    UI.FitFilterRow()
    return box
end

function UI.EnsureFilterBoxLater()
    local function attempt() UI.EnsureFilterBox() end
    if type(_G.C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0, attempt)
    else
        attempt()
    end
end

-- ==== "Profitable" toggle in the profession window header ====
-- This client exposes no named frames in the profession window (the /pp header
-- dump shows "<?>" everywhere) and the template checkbox art does not render.
-- So the toggle is a plain Button with a text caption in the window title bar,
-- left of the close button: text rendering is the one thing proven to work here.

local function objectType(frame)
    local getter = frame and frame.GetObjectType
    if type(getter) ~= "function" then return nil end
    local ok, kind = pcall(getter, frame)
    if ok and type(kind) == "string" then return kind end
    return nil
end

local function objectName(frame)
    local getter = frame and frame.GetName
    if type(getter) ~= "function" then return nil end
    local ok, name = pcall(getter, frame)
    if ok and type(name) == "string" and name ~= "" then return name end
    return nil
end

-- "[x] Выгодное" / "[ ] Выгодное": ASCII brackets render in any client font.
local function advToggleText(enabled)
    return (enabled and "[x] " or "[ ] ") .. L.ADV_SECTION
end

local function updateAdvToggle(button)
    button = button or UI._advCheck
    if type(button) ~= "table" then return false end
    local enabled = Addon.IsAdvEnabled()
    local label = button.ProfessionsProfit_Label
    if label then
        label:SetText(advToggleText(enabled))
        local color = enabled and Config.COLOR_PROFIT or Config.COLOR_MUTED
        label:SetVertexColor(color[1], color[2], color[3])
    end
    return true
end

local function advToggleClicked()
    local enabled = not Addon.IsAdvEnabled()
    Addon.SetAdvEnabled(enabled)
    UI.SyncAdvCheck()
    if enabled then
        UI.EnsureProfitableSection(true)
        Addon.Log("INFO", L.CMD_ADV_ON)
    else
        UI.RemoveProfitableSection()
        Addon.Log("INFO", L.CMD_ADV_OFF)
    end
end

-- Sync only redraws the caption: it never toggles the setting, so /pp adv on|off
-- and the click handler can both call it safely.
function UI.SyncAdvCheck()
    return updateAdvToggle(UI._advCheck)
end

local function recipeList()
    local page = _G.ProfessionsFrame and _G.ProfessionsFrame.CraftingPage
    return page and page.RecipeList or nil
end

-- The list container is a child of the page; the page is big enough to cover the
-- strip above the list, so the toggle is not clipped by the list bounds.
local function advParent(list)
    local parent = Addon.SafeCall(list.GetParent, list)
    if type(parent) ~= "table" then return list end
    return parent
end

function UI.ReanchorAdvCheck()
    local button = UI._advCheck
    local list = recipeList()
    if type(button) ~= "table" or type(list) ~= "table" then return false end
    button:ClearAllPoints()
    -- Free strip between the skill bar and the first row of the recipe list
    -- (still inside the list container, the only subtree this addon paints in).
    button:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 2, 3)
    return true
end

-- Diagnostics ("/pp header"): where the toggle ended up (parent, anchor, text,
-- on-screen rect) plus the profession window frame tree.
function UI.DumpProfessionHeader()
    local frame = _G.ProfessionsFrame
    if type(frame) ~= "table" then
        Addon.Log("INFO", "ProfessionsFrame: not loaded")
        return
    end

    Addon.Log("INFO", "Window: left=%s top=%s width=%s height=%s level=%s",
        tostring(Addon.SafeCall(frame.GetLeft, frame)),
        tostring(Addon.SafeCall(frame.GetTop, frame)),
        tostring(Addon.SafeCall(frame.GetWidth, frame)),
        tostring(Addon.SafeCall(frame.GetHeight, frame)),
        tostring(Addon.SafeCall(frame.GetFrameLevel, frame)))

    local list = recipeList()
    if type(list) == "table" then
        Addon.Log("INFO", "List: left=%s top=%s right=%s bottom=%s level=%s",
            tostring(Addon.SafeCall(list.GetLeft, list)),
            tostring(Addon.SafeCall(list.GetTop, list)),
            tostring(Addon.SafeCall(list.GetRight, list)),
            tostring(Addon.SafeCall(list.GetBottom, list)),
            tostring(Addon.SafeCall(list.GetFrameLevel, list)))
    end

    local _, _, root = listProvider()
    local group = type(root) == "table" and findAdvGroup(root) or nil
    if group then
        Addon.Log("INFO", "Profitable group node: present")
        dumpMatching("AdvNode", group, { "" }, 8)
    else
        Addon.Log("INFO", "Profitable group node: not present")
    end

    local button = UI._advCheck
    if type(button) == "table" then
        local ok, point, _, relativePoint, x, y = pcall(button.GetPoint, button, 1)
        local label = button.ProfessionsProfit_Label
        Addon.Log("INFO", "Toggle: parent=%s shown=%s visible=%s enabled=%s text=%s point=%s/%s (%s,%s) rect=(%s,%s)-(%s,%s)",
            tostring(objectName(button:GetParent()) or "<anon>"),
            tostring(Addon.SafeCall(button.IsShown, button)),
            tostring(Addon.SafeCall(button.IsVisible, button)),
            tostring(Addon.IsAdvEnabled()),
            tostring(label and Addon.SafeCall(label.GetText, label) or "?"),
            tostring(ok and point or "?"),
            tostring(ok and relativePoint or "?"),
            tostring(ok and x or "?"),
            tostring(ok and y or "?"),
            tostring(Addon.SafeCall(button.GetLeft, button)),
            tostring(Addon.SafeCall(button.GetBottom, button)),
            tostring(Addon.SafeCall(button.GetRight, button)),
            tostring(Addon.SafeCall(button.GetTop, button)))
    else
        Addon.Log("INFO", "Toggle: not created yet")
    end

    local left = 24
    local function walk(node, depth)
        if depth > 4 or left <= 0 then return end
        local getChildren = node and node.GetChildren
        if type(getChildren) ~= "function" then return end
        local children = Addon.SafeCall(getChildren, node)
        if type(children) ~= "table" then return end
        for _, child in ipairs(children) do
            if left <= 0 then return end
            left = left - 1
            Addon.Log("INFO", "%s%s [%s] shown=%s",
                string.rep(" ", depth * 2),
                tostring(objectName(child) or "<anon>"),
                tostring(objectType(child)),
                tostring(Addon.SafeCall(child.IsShown, child)))
            walk(child, depth + 1)
        end
    end
    walk(frame, 0)
    if left <= 0 then Addon.Log("INFO", "(truncated)") end
    -- Create/re-anchor right away: this command is also the manual fallback when
    -- the toggle was built before the window existed.
    UI.EnsureAdvCheck()
    UI.ReanchorAdvCheck()
end

function UI.EnsureAdvCheck()
    local list = recipeList()
    if type(list) ~= "table" then return false end
    local parent = advParent(list)

    local button = UI._advCheck
    if type(button) == "table" and button:GetParent() ~= parent then
        local ok = pcall(button.SetParent, button, parent)
        if not ok then UI._advCheck = nil end
    end
    button = UI._advCheck
    if type(button) == "table" and button:GetParent() == parent then
        UI.ReanchorAdvCheck()
        UI.FitFilterRow()
        UI.SyncAdvCheck()
        return true
    end
    UI._advCheck = nil

    -- Anonymous frame: a fixed global name would collide with a stale instance.
    button = CreateFrame("Button", nil, parent)
    button:SetSize(84, 18)
    local level = Addon.SafeCall(parent.GetFrameLevel, parent)
    if type(level) == "number" then button:SetFrameLevel(level + 20) end

    local label = button:CreateFontString(nil, "OVERLAY", Config.FONT)
    label:SetPoint("RIGHT", button, "RIGHT", 0, 0)
    label:SetJustifyH("RIGHT")
    button.ProfessionsProfit_Label = label

    button:SetScript("OnClick", advToggleClicked)
    button:SetScript("OnEnter", function(self)
        local text = self.ProfessionsProfit_Label
        if text then text:SetVertexColor(1, 0.82, 0) end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(L.ADV_SECTION, 1, 1, 1)
        GameTooltip:AddLine(L.ADV_CHECK_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        updateAdvToggle(self)
        GameTooltip_Hide()
    end)

    UI._advCheck = button
    UI.ReanchorAdvCheck()
    UI.FitFilterRow()
    UI.SyncAdvCheck()
    return true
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

local function refreshScrollBox(scrollBox)
    -- Canonical API first: the view knows every live element frame.
    local forEach = scrollBox.ForEachFrame
    if type(forEach) == "function" then
        Addon.SafeCall(forEach, scrollBox, refreshButton)
        return
    end

    local getFrames = scrollBox.GetFrames
    if type(getFrames) == "function" then
        local frames = Addon.SafeCall(getFrames, scrollBox)
        if type(frames) == "table" then
            for _, frame in ipairs(frames) do refreshButton(frame) end
            return
        end
    end

    refreshContainer(scrollBox)
    local target = scrollBox.ScrollTarget
    if type(target) ~= "table" and type(scrollBox.GetTarget) == "function" then
        target = Addon.SafeCall(scrollBox.GetTarget, scrollBox)
    end
    refreshContainer(target)
end

function UI.RefreshVisibleRows()
    UI._rowCount = 0
    local scrollBox = UI.GetRecipeScrollBox()
    if not scrollBox then return 0 end

    local ok = pcall(function()
        refreshScrollBox(scrollBox)
        -- Safety net: rows seen earlier but not returned by the view right now.
        for button in pairs(UI._rows) do
            if type(button) == "table" and button:IsShown() then
                refreshButton(button)
            end
        end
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

-- Price database changes are detected by comparing the exact prices we already used.
-- Cheap (table lookups only) and independent of Auctionator's optional update callback.
function UI.StartPolling()
    if UI._polling then return end
    if type(_G.C_Timer) ~= "table" or type(C_Timer.NewTicker) ~= "function" then return end
    local interval = Config.POLL_INTERVAL
    if type(interval) ~= "number" or interval <= 0 then interval = 2 end

    UI._polling = true
    C_Timer.NewTicker(interval, function()
        if not Addon.IsEnabled() then return end
        local scrollBox = UI.GetRecipeScrollBox()
        if not scrollBox or not scrollBox:IsShown() then return end

        local visibleRecipes = {}
        local pending = false
        for button in pairs(UI._rows) do
            if type(button) == "table" and button:IsShown() then
                local recipeID = button.ProfessionsProfit_RecipeID
                if recipeID then
                    visibleRecipes[recipeID] = true
                    if not button.ProfessionsProfit_HasValue then pending = true end
                end
            end
        end

        UI._pollTicks = (UI._pollTicks or 0) + 1
        local retryEvery = Config.RETRY_POLLS or 5
        local retryPending = pending and retryEvery > 0 and (UI._pollTicks % retryEvery == 0)

        -- Rows without any price have nothing to compare: retry them from time to time.
        if retryPending or Core.PricesChanged(visibleRecipes) then
            Core.Invalidate()
            UI.RefreshVisibleRows()
        end

        UI.EnsureProfitableSection()

        -- Profession switch may happen without a callback we can hook: the new
        -- profession has its own filter, so re-read the value for the box.
        local professionID = Addon.GetActiveSkillLineID()
        if professionID ~= UI._lastProfessionID then
            UI._lastProfessionID = professionID
            UI.SyncFilterBox()
            UI.SyncAdvCheck()
        end
    end)
end

-- ==== Item tooltip ====

local function tooltipItemID(tooltip)
    local getItem = tooltip and tooltip.GetItem
    if type(getItem) ~= "function" then return nil end
    -- Plain pcall: Addon.SafeCall returns only the first value, and the item link
    -- is the second one.
    local ok, _, link = pcall(getItem, tooltip)
    if not ok or type(link) ~= "string" then return nil end
    -- The link can be a restricted value on 12.x clients: never let matching it
    -- break the tooltip.
    local matched, itemID = pcall(string.match, link, "item:(%d+)")
    if not matched or not itemID then return nil end
    local converted, number = pcall(tonumber, itemID)
    if not converted then return nil end
    return number
end

-- Never call tonumber on a value that may be restricted/secret: only the two
-- plain types are converted, and conversion itself is guarded.
local function asItemID(value)
    if type(value) == "number" then return value end
    if type(value) == "string" then
        local ok, number = pcall(tonumber, value)
        return ok and number or nil
    end
    return nil
end

local function addRow(tooltip, left, right, color)
    color = color or Config.COLOR_PRICE
    tooltip:AddDoubleLine(left, right,
        Config.COLOR_MUTED[1], Config.COLOR_MUTED[2], Config.COLOR_MUTED[3],
        color[1], color[2], color[3])
end

-- Diagnostics only: why a tooltip got (or did not get) its profit lines.
function UI.LogTooltipItem(itemID, spell, reason, value)
    local log = UI._tooltipLog
    if type(log) ~= "table" then
        log = {}
        UI._tooltipLog = log
    end
    table.insert(log, 1, { itemID = itemID, spell = spell, reason = reason, value = value })
    for index = 4, #log do log[index] = nil end
end

function UI.GetTooltipLog()
    return UI._tooltipLog or {}
end

local function drawProfit(tooltip, details)
    local profitColor
    if details.value < 0 then
        profitColor = Config.COLOR_LOSS
    elseif details.partial then
        profitColor = Config.COLOR_PARTIAL
    else
        profitColor = Config.COLOR_PROFIT
    end

    tooltip:AddLine(" ")

    -- What the crafted item brings in on the auction house (after Auctionator's
    -- cut), then the profit and the cost it was calculated from. All three come
    -- from Auctionator's price database; the "xN" suffix marks a craft that
    -- produces several items at once.
    local valueText = Addon.FormatMoney(details.saleValue)
    if type(details.count) == "number" and details.count > 1 then
        valueText = valueText .. " x" .. details.count
    end
    addRow(tooltip, L.TT_VALUE, valueText, Config.COLOR_PRICE)
    addRow(tooltip, L.TT_PROFIT, Addon.FormatProfit(details.value, details.partial), profitColor)
    addRow(tooltip, L.TT_COST, Addon.FormatMoney(details.cost), Config.COLOR_COST)

    -- Only re-show a tooltip that is already visible (the lines were appended to
    -- a finished tooltip and it has to recalculate its size). Showing a tooltip
    -- that is still being built would flash a half-built frame on screen.
    if type(tooltip.IsShown) == "function" and Addon.SafeCall(tooltip.IsShown, tooltip) then
        Addon.SafeCall(tooltip.Show, tooltip)
    end
end

-- Remembers which recipe the tooltip is being built for. Called from the Set*
-- hooks, before the tooltip is finished: recipe tooltips are rebuilt several
-- times (product stats), and by the end GetItem() may return the product.
-- `itemID` is passed explicitly by SetItemKey/SetItemByID: in the modern auction
-- house the tooltip's own link is the crafted product, while the argument is the
-- recipe item that is actually listed.
local function noteRecipeItem(tooltip, itemID)
    if type(itemID) ~= "number" then itemID = tooltipItemID(tooltip) end
    if not itemID then return end

    if Core.GetRecipeSpellForItem(itemID) then
        local details = Core.GetProfitForItem(itemID)
        tooltip.ProfessionsProfitState = {
            recipeItemID = itemID,
            productItemID = details and details.outputItemID or nil,
        }
        return
    end

    local state = tooltip.ProfessionsProfitState
    if not (type(state) == "table" and state.productItemID == itemID) then
        tooltip.ProfessionsProfitState = nil
    end
end

UI.NoteTooltipItem = noteRecipeItem

-- The same tooltip is reached from several places: the Set* hooks, the
-- TooltipDataProcessor post-call and the deferred safety draw. Appending the
-- same block twice makes the tooltip jump and looks like flicker, so remember
-- what was drawn and how many lines the tooltip had afterwards. A rebuild
-- (recipe -> product stats, price refresh, re-set by Auctionator) clears the
-- lines, so the count drops below the recorded one and the block is drawn again.
local function profitBlockKey(recipeItemID, details)
    return table.concat({
        tostring(recipeItemID),
        tostring(details.value),
        tostring(details.saleValue),
        tostring(details.cost),
        tostring(details.count),
        tostring(details.partial),
    }, "|")
end

local function profitBlockDrawn(tooltip, key)
    if tooltip.ProfessionsProfitBlockKey ~= key then return false end
    local recorded = tooltip.ProfessionsProfitBlockLines
    local current = Addon.SafeCall(tooltip.NumLines, tooltip)
    if type(recorded) ~= "number" or type(current) ~= "number" then return true end
    return current >= recorded
end

-- Draws the lines on a finished tooltip. The recipe is taken from the current
-- item or, when the tooltip now shows the crafted product, from the remembered
-- recipe (see noteRecipeItem).
function UI.AddRecipeProfitToTooltip(tooltip)
    if type(tooltip) ~= "table" then return end
    if not Addon.IsEnabled() or not Addon.IsAuctionTooltipEnabled() then return end

    local itemID = tooltipItemID(tooltip)
    local state = tooltip.ProfessionsProfitState
    local recipeItemID
    if itemID and Core.GetRecipeSpellForItem(itemID) then
        recipeItemID = itemID
    elseif type(state) == "table" and (itemID == nil or itemID == state.productItemID) then
        recipeItemID = state.recipeItemID
    end
    if not recipeItemID then return end

    local details, reason = Core.GetProfitForItem(recipeItemID)
    local spell = Core.GetRecipeSpellForItem(recipeItemID)
    if not details then
        UI.LogTooltipItem(recipeItemID, spell, reason or "REASON_ERROR")
        return
    end

    local key = profitBlockKey(recipeItemID, details)
    if profitBlockDrawn(tooltip, key) then return end

    UI.LogTooltipItem(recipeItemID, spell, nil, details.value)
    drawProfit(tooltip, details)
    tooltip.ProfessionsProfitBlockKey = key
    tooltip.ProfessionsProfitBlockLines = Addon.SafeCall(tooltip.NumLines, tooltip)
end

-- Safety net for the Set* hooks: item tooltips on this client are rebuilt in
-- several passes (recipe -> product stats -> prices), and anything added from
-- inside SetItem can be wiped by a later pass. Drawing synchronously from the
-- TooltipDataProcessor post-call already covers the finished tooltip; this
-- deferred draw only fills the block back in when that path did not run.
-- The token is per tooltip: a draw for one frame must not cancel the draw for
-- another one (GameTooltip and comparison/ItemRef tooltips can be filled in the
-- same frame). UI.AddRecipeProfitToTooltip never adds the block twice.
local function scheduleDraw(tooltip)
    if type(tooltip) ~= "table" then return end
    tooltip.ProfessionsProfitDrawToken = (tooltip.ProfessionsProfitDrawToken or 0) + 1
    local token = tooltip.ProfessionsProfitDrawToken

    local function run()
        if token ~= tooltip.ProfessionsProfitDrawToken then return end
        if type(tooltip) ~= "table" then return end
        if type(tooltip.IsShown) == "function" and not tooltip:IsShown() then return end
        UI.AddRecipeProfitToTooltip(tooltip)
    end

    if type(_G.C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0, run)
    else
        run()
    end
end

-- SetItemKey(itemID, ...) / SetItemByID(itemID): the argument is the listed item,
-- even when the tooltip itself already shows the crafted product.
local function hookItemID(method, arg1)
    if method == "SetItemKey" or method == "SetItemByID" then
        return asItemID(arg1)
    end
    return nil
end

-- Modern clients fire this after every item tooltip is built, including the
-- auction house's SetItemKey path where the tooltip's own link can be the
-- crafted product. This is the only place where the lines are drawn in the same
-- frame the tooltip appears; the Set* hooks below only keep the recipe state and
-- arm the deferred safety net for older clients.
local function tryTooltipDataProcessor()
    local processor = _G.TooltipDataProcessor
    if type(processor) ~= "table" or type(processor.AddTooltipPostCall) ~= "function" then return false end
    local enum = _G.Enum and Enum.TooltipDataType
    local itemType = enum and enum.Item
    if itemType == nil then return false end

    local function isMainTooltip(tooltip)
        return tooltip == _G.GameTooltip or tooltip == _G.ItemRefTooltip
    end

    local ok = pcall(processor.AddTooltipPostCall, itemType, function(tooltip, data)
        if not isMainTooltip(tooltip) then return end
        local itemID = asItemID(data and data.id)
        local success = pcall(function()
            noteRecipeItem(tooltip, itemID)
            -- Draw in the same frame the tooltip is built: a deferred draw leaves
            -- one frame where the tooltip is shown without our block, and on
            -- recipe tooltips that get rebuilt (item data, Auctionator prices)
            -- that reads as constant flicker.
            UI.AddRecipeProfitToTooltip(tooltip)
            scheduleDraw(tooltip)
        end)
        return success
    end)
    return ok
end

function UI.TryHookTooltip()
    if UI._tooltipHooked then
        -- The item hooks are in place; TooltipDataProcessor/Enum may not have
        -- been ready on an earlier event, so retry only that part.
        if not UI._processorRegistered then
            UI._processorRegistered = tryTooltipDataProcessor()
            if UI._processorRegistered then
                UI._tooltipMode = "dataprocessor+sync"
            end
        end
        return true
    end

    -- Hook the Set* methods (the same entry points Auctionator uses): they are
    -- the only reliable way to know which item the tooltip is being built for.
    -- SetItemKey is the modern auction house ("browse results") entry point.
    local methods = { "SetItem", "SetHyperlink", "SetAuctionItem", "SetItemByID", "SetItemByGUID", "SetItemKey" }
    local hooked = false
    local frames = { _G.GameTooltip, _G.ItemRefTooltip }
    for _, frame in ipairs(frames) do
        if frame then
            -- A new tooltip starts with SetOwner: forget the previous recipe.
            if type(frame.SetOwner) == "function" then
                pcall(hooksecurefunc, frame, "SetOwner", function(tooltip)
                    tooltip.ProfessionsProfitState = nil
                end)
            end
            for _, method in ipairs(methods) do
                if type(frame[method]) == "function" then
                    local ok = pcall(hooksecurefunc, frame, method, function(tooltip, arg1)
                        noteRecipeItem(tooltip, hookItemID(method, arg1))
                        scheduleDraw(tooltip)
                    end)
                    if ok then hooked = true end
                end
            end
        end
    end
    local processor = tryTooltipDataProcessor()
    UI._processorRegistered = processor
    UI._tooltipMode = processor and "dataprocessor+sync" or (hooked and "deferred" or nil)
    UI._tooltipHooked = hooked or processor
    return UI._tooltipHooked
end

function UI.GetTooltipHookMode()
    return UI._tooltipMode
end

function UI.IsTooltipHooked()
    return UI._tooltipHooked == true
end

-- ==== Hook installation ====

function UI.TryHook()
    -- Independent from the recipe list: the item tooltip works on its own.
    UI.TryHookTooltip()
    UI.TryHookProfitableSection()
    UI.HookProfessionChanged()
    UI.EnsureAdvCheck()
    UI.SyncFilterBox()

    local mixin = _G.ProfessionsRecipeListRecipeMixin
    if type(mixin) ~= "table" or type(mixin.Init) ~= "function" then
        return false, "REASON_MIXIN"
    end

    if not UI._hooked then
        hooksecurefunc(mixin, "Init", UI.OnRowInit)
        UI._hooked = true
    end

    Core.RegisterAuctionator()
    UI.StartPolling()
    UI.EnsureFilterBoxLater()

    -- Rows may have been created before the hook (e.g. the list was built earlier).
    if UI.GetRecipeScrollBox() then
        if type(_G.C_Timer) == "table" and type(C_Timer.After) == "function" then
            C_Timer.After(0, function() UI.RefreshVisibleRows() end)
            C_Timer.After(1, function() UI.EnsureProfitableSection() end)
        else
            UI.RefreshVisibleRows()
            UI.EnsureProfitableSection()
        end
    end
    return true, nil
end

function UI.IsHooked()
    return UI._hooked
end

_G.ProfessionsProfit = Addon
