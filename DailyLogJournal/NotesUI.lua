-- Daily Log Journal : onglets « Todo » et « Notes » de la fenêtre principale.
-- Les deux onglets partagent le même modèle de panneau (saisie + liste).
-- Notes et todos sont partagés entre les personnages du compte (Notes.lua) :
-- le bouton « Persos » de chaque ligne choisit les personnages qui le voient.
local _, ns = ...

local CONTENT_WIDTH = ns.PANEL_WIDTH - 40
local TARGET_WIDTH = 74
local TEXT_WIDTH = CONTENT_WIDTH - 60 - TARGET_WIDTH

local loginText = ""   -- rappel de la session précédente, affiché au login

local function CreateRow(panel, index)
    local row = CreateFrame("Frame", nil, panel.content)
    row:SetWidth(CONTENT_WIDTH)

    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("TOPLEFT", 0, 2)
    row.check:SetScript("OnClick", function(self)
        ns.SetTodoDone(row.item, self:GetChecked())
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
        ns.HideTargetPicker()
        if panel.kind == "todo" then
            ns.RemoveTodo(row.item)
        else
            ns.RemoveNote(row.item)
        end
    end)

    -- Personnages qui voient cette ligne : clic pour les choisir.
    row.target = ns.CreateButton(row, "", TARGET_WIDTH, function(self)
        ns.ToggleTargetPicker(row.item, self)
    end)
    row.target:SetHeight(18)
    row.target:SetPoint("TOPRIGHT", -22, 1)
    if row.target.SetNormalFontObject then
        row.target:SetNormalFontObject("GameFontHighlightSmall")
    end
    row.target:SetScript("OnEnter", function(self)
        local item = row.item
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Visible pour : " .. ns.TargetsLongLabel(item))
        if item.author then
            GameTooltip:AddLine(("Écrit par %s le %s"):format(ns.CharacterName(item.author),
                date("%d/%m/%Y", item.created)), 1, 1, 1)
        end
        if item.done and item.doneBy then
            GameTooltip:AddLine(("Fait par %s le %s"):format(ns.CharacterName(item.doneBy),
                date("%d/%m/%Y", item.doneTime)), 1, 1, 1)
        end
        GameTooltip:AddLine("Clic : choisir les personnages", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    row.target:SetScript("OnLeave", function() GameTooltip:Hide() end)

    panel.rows[index] = row
    return row
end

local function LayoutRow(panel, row, index, item, y)
    row.index = index
    row.item = item
    local isTodo = panel.kind == "todo"
    local here = ns.IsVisibleHere(item)
    row.check:SetShown(isTodo)
    row.bullet:SetShown(not isTodo)
    local text = item.text
    if not here then
        -- Affiché seulement avec « Voir aussi ceux des autres persos ».
        text = ns.Ink("dim", text .. " (autres persos)")
    elseif isTodo and item.done then
        text = ns.Ink("dim", text)
    end
    if isTodo then
        row.check:SetChecked(item.done)
    end
    row.text:SetText(text)
    row.target:SetText(ns.TargetsLabel(item))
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

local function ShowOthers()
    return ns.db.settings.showOtherCharsItems == true
end

local function Refresh(panel)
    local isTodo = panel.kind == "todo"
    local all = ShowOthers()
    local items = isTodo and ns.GetTodos(all) or ns.GetNotes(all)
    if isTodo then
        panel.header:SetText(("Todo : %d à faire sur %d"):format(ns.CountOpenTodos(), #ns.GetTodos()))
    else
        panel.header:SetText(("Notes : %d"):format(#ns.GetNotes()))
    end
    panel.othersCheck:SetChecked(all)
    panel.subtitle:SetText(loginText)
    panel.empty:SetShown(#items == 0)

    local y = 0
    for i, item in ipairs(items) do
        local row = panel.rows[i] or CreateRow(panel, i)
        y = LayoutRow(panel, row, i, item, y)
    end
    for i = #items + 1, #panel.rows do panel.rows[i]:Hide() end
    panel.content:SetHeight(math.max(y, 1))
    ns.RefreshTargetPicker()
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
        scroll:SetPoint("BOTTOMRIGHT", -26, 34)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(CONTENT_WIDTH, 1)
        scroll:SetScrollChild(content)
        panel.content = content

        panel.empty = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontDisable"), "dim")
        panel.empty:SetPoint("TOPLEFT", 8, -62)
        panel.empty:SetText(kind == "todo" and "Rien à faire pour l'instant."
            or "Aucune note. Écrivez ci-dessus ce qu'il faut retenir pour la prochaine fois.")
        panel:SetScript("OnHide", function() ns.HideTargetPicker() end)

        -- Afficher aussi les lignes réservées à d'autres personnages, pour
        -- pouvoir les réaffecter depuis n'importe quel personnage.
        panel.othersCheck = ns.CreateCheck(panel, "Voir aussi ceux des autres persos", function(v)
            ns.db.settings.showOtherCharsItems = v
            ns.RefreshNotesWindow()
        end)
        panel.othersCheck:SetPoint("BOTTOMLEFT", 4, 4)

        if kind == "todo" then
            local clean = ns.CreateButton(panel, "Retirer les terminés", 160,
                function() ns.ClearDoneTodos() end)
            clean:SetPoint("BOTTOMRIGHT", -4, 4)
        end
    end
end

-- Choix des personnages d'une note ou d'un todo ------------------------------
-- Petit cadre ouvert sous le bouton « Persos » d'une ligne : une case
-- « Tous les personnages », puis une case par personnage connu du compte.
-- Chaque clic s'applique tout de suite (ns.SetTargets / ns.ToggleTarget).

local picker

local function ClassColored(c)
    local color = RAID_CLASS_COLORS and c.class and RAID_CLASS_COLORS[c.class]
    local name = ns.CharacterName(c.key)
    if color and color.colorStr then
        return "|c" .. color.colorStr .. name .. "|r"
    end
    return name
end

local function PickerCheck(index)
    local check = ns.CreateCheck(picker, "", function(v)
        local item = picker.item
        if not item then return end
        if index == 0 then
            -- « Tous » coché : tout le compte ; décoché : ce personnage seul.
            if v then
                ns.SetTargets(item, nil)
            else
                ns.SetTargets(item, { [ns.CharacterKey()] = true })
            end
        else
            local key = picker.checks[index].key
            if not ns.ToggleTarget(item, key) then
                ns.Print("au moins un personnage doit voir cette ligne.")
            end
        end
        ns.RefreshTargetPicker()
    end)
    check:SetPoint("TOPLEFT", 10, -48 - index * 24)
    picker.checks[index] = check
    return check
end

local function CreatePicker()
    local f = CreateFrame("Frame", "DailyLogJournalTargetPicker", ns.GetMainWindow() or UIParent, "BackdropTemplate")
    f:SetWidth(220)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
    end
    f.parchment = ns.CreateParchment(f, 3)
    ns.OnSkinChanged(function(skin)
        local journal = skin == "journal"
        f.parchment:SetShown(journal)
        if f.SetBackdropColor then
            if journal then
                f:SetBackdropColor(0, 0, 0, 0)
                f:SetBackdropBorderColor(0.45, 0.28, 0.12, 1)
            else
                f:SetBackdropColor(0, 0, 0, 0.9)
                f:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)
            end
        end
    end)
    f.title = ns.SkinText(f:CreateFontString(nil, "OVERLAY", "GameFontNormal"), "header")
    f.title:SetPoint("TOPLEFT", 10, -9)
    f.title:SetText("Visible pour :")
    f.subtitle = ns.SkinText(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), "bodySmall")
    f.subtitle:SetPoint("TOPLEFT", 10, -28)
    f.subtitle:SetWidth(200)
    f.subtitle:SetJustifyH("LEFT")
    f.subtitle:SetWordWrap(false)
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetSize(20, 20)
    f.close:SetPoint("TOPRIGHT", -2, -2)
    f.close:SetScript("OnClick", function() f:Hide() end)
    f.checks = {}
    f:Hide()
    picker = f
    PickerCheck(0).label:SetText("Tous les personnages")
    return f
end

-- Met à jour les cases du cadre (après un clic ou un changement de données).
function ns.RefreshTargetPicker()
    if not picker or not picker:IsShown() then return end
    local item = picker.item
    local known = ns.GetKnownCharacters()
    picker.subtitle:SetText(item.text)
    picker.checks[0]:SetChecked(item.targets == nil)
    for i, c in ipairs(known) do
        local check = picker.checks[i] or PickerCheck(i)
        check.key = c.key
        check.label:SetText(ClassColored(c) .. (c.key == ns.CharacterKey() and " (vous)" or ""))
        check:SetChecked(item.targets == nil or item.targets[c.key] == true)
        check:Show()
        check.label:Show()
    end
    for i = #known + 1, #picker.checks do
        picker.checks[i]:Hide()
        picker.checks[i].label:Hide()
    end
    picker:SetHeight(58 + (#known + 1) * 24)
end

function ns.ShowTargetPicker(item, anchor)
    picker = picker or CreatePicker()
    picker.item = item
    picker.anchor = anchor
    picker:ClearAllPoints()
    picker:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    picker:Show()
    ns.RefreshTargetPicker()
end

function ns.ToggleTargetPicker(item, anchor)
    if picker and picker:IsShown() and picker.item == item then
        picker:Hide()
    else
        ns.ShowTargetPicker(item, anchor)
    end
end

function ns.HideTargetPicker()
    if picker then picker:Hide() end
end

function ns.GetTargetPicker()
    return picker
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
        key = (ns.CountOpenTodos() > 0 or #ns.GetNotes() == 0) and "todo" or "note"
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
