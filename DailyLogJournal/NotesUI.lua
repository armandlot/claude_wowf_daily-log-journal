-- Daily Log Journal : fenêtre des notes et de la todo list.
-- Créée à la première ouverture ; rafraîchie par ns.RefreshNotesWindow().
local _, ns = ...

local WIDTH, HEIGHT = 420, 480
local CONTENT_WIDTH = WIDTH - 60
local TEXT_WIDTH = CONTENT_WIDTH - 60

local window
local rows, headers = {}, {}

local function CreateHeader(parent, index)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetJustifyH("LEFT")
    headers[index] = fs
    return fs
end

local function CreateRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(CONTENT_WIDTH)

    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("TOPLEFT", 0, 2)
    row.check:SetScript("OnClick", function(self)
        ns.SetTodoDone(row.index, self:GetChecked())
    end)

    row.bullet = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.bullet:SetPoint("TOPLEFT", 8, -2)
    row.bullet:SetText("•")

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.text:SetPoint("TOPLEFT", 26, -2)
    row.text:SetWidth(TEXT_WIDTH)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(true)

    row.delete = CreateFrame("Button", nil, row, "UIPanelCloseButton")
    row.delete:SetSize(20, 20)
    row.delete:SetPoint("TOPRIGHT", 0, 2)
    row.delete:SetScript("OnClick", function()
        if row.kind == "todo" then
            ns.RemoveTodo(row.index)
        else
            ns.RemoveNote(row.index)
        end
    end)

    rows[index] = row
    return row
end

-- Place une ligne sous la précédente ; renvoie la nouvelle position y.
local function LayoutRow(row, kind, index, item, y)
    row.kind, row.index = kind, index
    local isTodo = kind == "todo"
    row.check:SetShown(isTodo)
    row.bullet:SetShown(not isTodo)
    if isTodo then
        row.check:SetChecked(item.done)
        row.text:SetText(item.done and ("|cff888888" .. item.text .. "|r") or item.text)
    else
        row.text:SetText(item.text)
    end
    local height = math.max(20, row.text:GetStringHeight() + 6)
    row:SetHeight(height)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    row:Show()
    return y + height
end

function ns.RefreshNotesWindow()
    if not window or not window:IsShown() then return end
    local content = window.content
    local notes, todos = ns.db.notes, ns.db.todos
    local y, r, h = 0, 0, 0

    local function Header(text)
        h = h + 1
        local fs = headers[h] or CreateHeader(content, h)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 0, -y)
        fs:SetText(text)
        fs:Show()
        y = y + 20
    end

    local function Item(kind, index, item)
        r = r + 1
        local row = rows[r] or CreateRow(content, r)
        y = LayoutRow(row, kind, index, item, y)
    end

    Header(("Todo (%d à faire)"):format(ns.CountOpenTodos()))
    if #todos == 0 then
        Header("|cff888888Rien à faire pour l'instant.|r")
    end
    for i, todo in ipairs(todos) do
        Item("todo", i, todo)
    end

    y = y + 10
    Header(("Notes (%d)"):format(#notes))
    if #notes == 0 then
        Header("|cff888888Aucune note.|r")
    end
    for i, note in ipairs(notes) do
        Item("note", i, note)
    end

    for i = r + 1, #rows do rows[i]:Hide() end
    for i = h + 1, #headers do headers[i]:Hide() end
    content:SetHeight(math.max(y, 1))

    window.autoCheck:SetChecked(ns.db.settings == nil or ns.db.settings.showNotesAtLogin ~= false)
end

local function AddFromInput(kind)
    local box = window.input
    local text = box:GetText()
    local added
    if kind == "note" then
        added = ns.AddNote(text)
    else
        added = ns.AddTodo(text)
    end
    if added then
        box:SetText("")
    end
    box:SetFocus()
end

local function CreateWindow()
    local f = CreateFrame("Frame", "DailyLogJournalNotesFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnShow", ns.RefreshNotesWindow)
    f:Hide()
    -- Échap ferme la fenêtre.
    table.insert(UISpecialFrames, f:GetName())

    if f.TitleText then
        f.TitleText:SetText("Journal : notes et todo")
    end

    f.subtitle = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.subtitle:SetPoint("TOPLEFT", 16, -32)
    f.subtitle:SetPoint("TOPRIGHT", -16, -32)
    f.subtitle:SetJustifyH("LEFT")

    -- Saisie : Entrée ajoute un todo, les boutons choisissent le type.
    local input = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    input:SetSize(WIDTH - 170, 22)
    input:SetPoint("TOPLEFT", 22, -52)
    input:SetAutoFocus(false)
    input:SetMaxLetters(255)
    input:SetScript("OnEnterPressed", function() AddFromInput("todo") end)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    f.input = input

    local addTodo = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    addTodo:SetSize(70, 22)
    addTodo:SetPoint("LEFT", input, "RIGHT", 8, 0)
    addTodo:SetText("+ Todo")
    addTodo:SetScript("OnClick", function() AddFromInput("todo") end)

    local addNote = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    addNote:SetSize(70, 22)
    addNote:SetPoint("LEFT", addTodo, "RIGHT", 4, 0)
    addNote:SetText("+ Note")
    addNote:SetScript("OnClick", function() AddFromInput("note") end)

    -- Liste défilante.
    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -84)
    scroll:SetPoint("BOTTOMRIGHT", -34, 44)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CONTENT_WIDTH, 1)
    scroll:SetScrollChild(content)
    f.content = content

    -- Bas de fenêtre : ouverture auto et nettoyage.
    local auto = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    auto:SetSize(24, 24)
    auto:SetPoint("BOTTOMLEFT", 14, 12)
    auto:SetScript("OnClick", function(self)
        ns.db.settings = ns.db.settings or {}
        ns.db.settings.showNotesAtLogin = self:GetChecked() and true or false
    end)
    local autoLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    autoLabel:SetPoint("LEFT", auto, "RIGHT", 2, 0)
    autoLabel:SetText("Ouvrir au login")
    f.autoCheck = auto

    local clean = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clean:SetSize(150, 22)
    clean:SetPoint("BOTTOMRIGHT", -14, 12)
    clean:SetText("Retirer les terminés")
    clean:SetScript("OnClick", function() ns.ClearDoneTodos() end)

    return f
end

-- Texte d'en-tête : rappel de la session précédente à l'ouverture au login.
local function PreviousSessionText()
    local sessions = ns.db.sessions
    local current = ns.GetCurrentSession and ns.GetCurrentSession()
    local previous = sessions[current and (#sessions - 1) or #sessions]
    if previous and previous.startTime then
        return ("Laissé à la session du %s."):format(date("%d/%m/%Y à %H:%M", previous.startTime))
    end
    return ""
end

function ns.ShowNotesWindow(atLogin)
    window = window or CreateWindow()
    window.subtitle:SetText(atLogin and PreviousSessionText() or "")
    window:Show()
    ns.RefreshNotesWindow()
end

function ns.ToggleNotesWindow()
    if window and window:IsShown() then
        window:Hide()
    else
        ns.ShowNotesWindow(false)
    end
end
