-- Daily Log Journal : onglets « Todo » et « Notes » de la fenêtre principale.
-- Les deux onglets partagent le même modèle de panneau (saisie + liste).
local _, ns = ...

local CONTENT_WIDTH = ns.PANEL_WIDTH - 40
local TEXT_WIDTH = CONTENT_WIDTH - 60

local loginText = ""   -- rappel de la session précédente, affiché au login

local function CreateRow(panel, index)
    local row = CreateFrame("Frame", nil, panel.content)
    row:SetWidth(CONTENT_WIDTH)

    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("TOPLEFT", 0, 2)
    row.check:SetScript("OnClick", function(self)
        ns.SetTodoDone(row.index, self:GetChecked())
    end)

    row.bullet = ns.SkinText(row:CreateFontString(nil, "OVERLAY", "GameFontHighlight"), "body")
    row.bullet:SetPoint("TOPLEFT", 8, -2)
    row.bullet:SetText("•")

    row.text = ns.SkinText(row:CreateFontString(nil, "OVERLAY", "GameFontHighlight"), "body")
    row.text:SetPoint("TOPLEFT", 26, -2)
    row.text:SetWidth(TEXT_WIDTH)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(true)

    row.delete = CreateFrame("Button", nil, row, "UIPanelCloseButton")
    row.delete:SetSize(20, 20)
    row.delete:SetPoint("TOPRIGHT", 0, 2)
    row.delete:SetScript("OnClick", function()
        if panel.kind == "todo" then
            ns.RemoveTodo(row.index)
        else
            ns.RemoveNote(row.index)
        end
    end)

    panel.rows[index] = row
    return row
end

local function LayoutRow(panel, row, index, item, y)
    row.index = index
    local isTodo = panel.kind == "todo"
    row.check:SetShown(isTodo)
    row.bullet:SetShown(not isTodo)
    if isTodo then
        row.check:SetChecked(item.done)
        row.text:SetText(item.done and ns.Ink("dim", item.text) or item.text)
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

local function AddFromInput(panel)
    local box = panel.input
    local added
    if panel.kind == "note" then
        added = ns.AddNote(box:GetText())
    else
        added = ns.AddTodo(box:GetText())
    end
    if added then
        box:SetText("")
    end
    box:SetFocus()
end

local function Refresh(panel)
    local isTodo = panel.kind == "todo"
    local items = isTodo and ns.db.todos or ns.db.notes
    if isTodo then
        panel.header:SetText(("Todo : %d à faire sur %d"):format(ns.CountOpenTodos(), #items))
    else
        panel.header:SetText(("Notes : %d"):format(#items))
    end
    panel.subtitle:SetText(loginText)
    panel.empty:SetShown(#items == 0)

    local y = 0
    for i, item in ipairs(items) do
        local row = panel.rows[i] or CreateRow(panel, i)
        y = LayoutRow(panel, row, i, item, y)
    end
    for i = #items + 1, #panel.rows do panel.rows[i]:Hide() end
    panel.content:SetHeight(math.max(y, 1))
end

local function Build(kind)
    return function(panel)
        panel.kind = kind
        panel.rows = {}

        panel.header = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontNormal"), "header")
        panel.header:SetPoint("TOPLEFT", 4, -4)
        panel.subtitle = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), "bodySmall")
        panel.subtitle:SetPoint("TOPRIGHT", -4, -6)
        panel.subtitle:SetJustifyH("RIGHT")

        -- Saisie : Entrée ou le bouton ajoute à la liste de l'onglet.
        local input = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        input:SetSize(ns.PANEL_WIDTH - 130, 22)
        input:SetPoint("TOPLEFT", 10, -24)
        input:SetAutoFocus(false)
        input:SetMaxLetters(255)
        ns.SkinText(input, "input")
        input:SetScript("OnEnterPressed", function() AddFromInput(panel) end)
        input:SetScript("OnEscapePressed", input.ClearFocus)
        panel.input = input

        local add = ns.CreateButton(panel, kind == "todo" and "+ Todo" or "+ Note", 100,
            function() AddFromInput(panel) end)
        add:SetPoint("LEFT", input, "RIGHT", 8, 0)

        -- Liste défilante.
        local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 4, -56)
        scroll:SetPoint("BOTTOMRIGHT", -26, kind == "todo" and 34 or 4)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(CONTENT_WIDTH, 1)
        scroll:SetScrollChild(content)
        panel.content = content

        panel.empty = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontDisable"), "dim")
        panel.empty:SetPoint("TOPLEFT", 8, -62)
        panel.empty:SetText(kind == "todo" and "Rien à faire pour l'instant."
            or "Aucune note. Écrivez ci-dessus ce qu'il faut retenir pour la prochaine fois.")

        if kind == "todo" then
            local clean = ns.CreateButton(panel, "Retirer les terminés", 160,
                function() ns.ClearDoneTodos() end)
            clean:SetPoint("BOTTOMRIGHT", -4, 4)
        end
    end
end

ns.RegisterTab("todo", "Todo", Build("todo"), Refresh)
ns.RegisterTab("note", "Notes", Build("note"), Refresh)

-- Rappel affiché au login : date et bilan d'or de la session précédente.
local function PreviousSessionText()
    local sessions = ns.db.sessions
    local current = ns.GetCurrentSession and ns.GetCurrentSession()
    local previous = sessions[current and (#sessions - 1) or #sessions]
    if previous and previous.startTime then
        local _, _, net = ns.GoldTotals(previous)
        return ("Laissé à la session du %s (or : %s)."):format(
            date("%d/%m/%Y à %H:%M", previous.startTime), ns.SignedMoney(net))
    end
    return ""
end

-- Points d'entrée gardés depuis la v0.3.0 (Notes.lua, /journal notes).
ns.RefreshNotesWindow = ns.RefreshMainWindow

-- Au login : onglet Todo s'il reste un todo à faire, sinon Notes.
function ns.ShowNotesWindow(atLogin)
    loginText = atLogin and PreviousSessionText() or ""
    local key = ns.GetCurrentTab and ns.GetCurrentTab()
    if atLogin or (key ~= "todo" and key ~= "note") then
        key = (ns.CountOpenTodos() > 0 or #ns.db.notes == 0) and "todo" or "note"
    end
    ns.ShowMainWindow(key)
end

function ns.ToggleNotesWindow(kind)
    local key = ns.GetCurrentTab()
    if ns.IsMainWindowShown() and (kind == nil and (key == "todo" or key == "note") or key == kind) then
        ns.ToggleMainWindow()
    elseif kind then
        loginText = ""
        ns.ShowMainWindow(kind)
    else
        ns.ShowNotesWindow(false)
    end
end
