-- Daily Log Journal : encart des todos à l'écran, façon suivi de quêtes.
-- Affiche les todos non terminés avec une case à cocher par ligne : cocher
-- met à jour les mêmes données que l'onglet Todo (ns.SetTodoDone), sans
-- ouvrir la fenêtre. L'encart se cache seul quand il n'y a aucun todo ouvert.
-- Réglages : settings.showTodoTracker (affiché ou non),
-- settings.trackerCollapsed (replié), settings.trackerPoint (position).
local _, ns = ...

local WIDTH = 230
local TEXT_WIDTH = WIDTH - 40
local MAX_ROWS = 8
local HEADER_HEIGHT = 22
local DEFAULT_POINT = { "TOPRIGHT", "TOPRIGHT", -90, -260 }

local tracker

local function Settings()
    return ns.db.settings
end

local function ApplyPosition()
    local p = Settings().trackerPoint or DEFAULT_POINT
    tracker:ClearAllPoints()
    tracker:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

local function SavePosition()
    local point, _, relPoint, x, y = tracker:GetPoint()
    if point then
        Settings().trackerPoint = { point, relPoint, math.floor(x + 0.5), math.floor(y + 0.5) }
    end
end

local function CreateRow(index)
    local row = CreateFrame("Frame", nil, tracker)
    row:SetWidth(WIDTH - 12)

    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(20, 20)
    row.check:SetPoint("TOPLEFT", 0, 3)
    row.check:SetScript("OnClick", function(self)
        ns.SetTodoDone(row.todoIndex, self:GetChecked() and true or false)
    end)

    row.text = ns.SkinText(row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), "bodySmall")
    row.text:SetPoint("TOPLEFT", 22, -1)
    row.text:SetWidth(TEXT_WIDTH)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(true)

    tracker.rows[index] = row
    return row
end

-- Indices (dans ns.db.todos) des todos non terminés, dans l'ordre.
function ns.GetOpenTodoIndexes()
    local list = {}
    for i, todo in ipairs(ns.db.todos) do
        if not todo.done then list[#list + 1] = i end
    end
    return list
end

local function ShowTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Todo : Daily Log Journal")
    GameTooltip:AddLine("Cocher une ligne : todo terminé", 1, 1, 1)
    GameTooltip:AddLine("Clic gauche : replier / déplier", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Clic droit : ouvrir l'onglet Todo", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Glisser le titre : déplacer", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Create()
    local f = CreateFrame("Frame", "DailyLogJournalTodoTracker", UIParent, "BackdropTemplate")
    f:SetWidth(WIDTH)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    -- La position est gardée dans DailyLogJournalDB, pas dans le cache
    -- d'interface du jeu.
    if f.SetDontSavePosition then f:SetDontSavePosition(true) end
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
    end
    -- Skin journal : page de parchemin à bord brun ; classique : fond sombre.
    f.parchment = ns.CreateParchment(f, 3)
    ns.OnSkinChanged(function(skin)
        local journal = skin == "journal"
        f.parchment:SetShown(journal)
        if f.SetBackdropColor then
            if journal then
                f:SetBackdropColor(0, 0, 0, 0)
                f:SetBackdropBorderColor(0.45, 0.28, 0.12, 1)
            else
                f:SetBackdropColor(0, 0, 0, 0.55)
                f:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)
            end
        end
    end)
    f.rows = {}
    tracker = f

    -- Barre de titre : glisser pour déplacer, clic gauche pour replier,
    -- clic droit pour ouvrir l'onglet Todo de la fenêtre.
    local header = CreateFrame("Button", nil, f)
    local dragging = false
    header:SetPoint("TOPLEFT", 6, -4)
    header:SetPoint("TOPRIGHT", -6, -4)
    header:SetHeight(HEADER_HEIGHT - 4)
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnMouseDown", function() dragging = false end)
    header:SetScript("OnDragStart", function()
        dragging = true
        f:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        SavePosition()
    end)
    header:SetScript("OnClick", function(_, mouse)
        -- Si un glisser se termine par un clic, on l'ignore.
        if dragging then return end
        if mouse == "RightButton" then
            ns.ToggleNotesWindow("todo")
        else
            Settings().trackerCollapsed = not Settings().trackerCollapsed
            ns.RefreshTodoTracker()
        end
    end)
    header:SetScript("OnEnter", ShowTooltip)
    header:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.header = header

    f.title = ns.SkinText(header:CreateFontString(nil, "OVERLAY", "GameFontNormal"), "header")
    f.title:SetPoint("LEFT", 2, 0)
    f.title:SetJustifyH("LEFT")

    -- Ligne « + N autres » quand la liste dépasse MAX_ROWS.
    f.more = ns.SkinText(f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"), "dimSmall")
    f.more:SetJustifyH("LEFT")

    ApplyPosition()
    return f
end

-- Reconstruit l'encart depuis ns.db.todos. Appelé à chaque changement des
-- todos (Notes.lua), au login et quand un réglage change.
function ns.RefreshTodoTracker()
    if not ns.db then return end
    local s = Settings()
    local open = ns.GetOpenTodoIndexes()
    if s.showTodoTracker == false or #open == 0 then
        if tracker then tracker:Hide() end
        return
    end
    tracker = tracker or Create()

    local collapsed = s.trackerCollapsed
    tracker.title:SetText(("%s Todo (%d)"):format(collapsed and "+" or "-", #open))

    local y = HEADER_HEIGHT + 2
    local shown = collapsed and 0 or math.min(#open, MAX_ROWS)
    for i = 1, shown do
        local todoIndex = open[i]
        local row = tracker.rows[i] or CreateRow(i)
        row.todoIndex = todoIndex
        row.check:SetChecked(false)
        row.text:SetText(ns.db.todos[todoIndex].text)
        local height = math.max(18, row.text:GetStringHeight() + 4)
        row:SetHeight(height)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 8, -y)
        row:Show()
        y = y + height
    end
    for i = shown + 1, #tracker.rows do tracker.rows[i]:Hide() end

    local hidden = collapsed and 0 or (#open - shown)
    tracker.more:SetShown(hidden > 0)
    if hidden > 0 then
        tracker.more:SetText(("+ %d autre(s), clic droit sur le titre"):format(hidden))
        tracker.more:ClearAllPoints()
        tracker.more:SetPoint("TOPLEFT", 12, -y)
        y = y + 16
    end

    tracker:SetHeight(y + 6)
    tracker:Show()
end

-- Affiche ou masque l'encart (réglage) ; renvoie le nouvel état.
function ns.ToggleTodoTracker()
    local s = Settings()
    s.showTodoTracker = s.showTodoTracker == false
    ns.RefreshTodoTracker()
    return s.showTodoTracker
end

function ns.ResetTodoTrackerPosition()
    Settings().trackerPoint = nil
    if tracker then ApplyPosition() end
end

function ns.GetTodoTracker()
    return tracker
end

ns.RegisterEvent("PLAYER_LOGIN", ns.RefreshTodoTracker)
