-- Daily Log Journal : fenêtre principale à onglets.
-- Chaque onglet est déclaré par ns.RegisterTab dans son propre fichier
-- (SessionUI.lua, NotesUI.lua, SettingsUI.lua) ; son contenu n'est construit
-- qu'à la première ouverture de l'onglet.
local _, ns = ...

local WIDTH, HEIGHT = 540, 520
-- Hauteur réservée au titre et aux onglets, et position des onglets,
-- selon le skin (le titre du skin journal est plus grand).
local LAYOUT = {
    classic = { panelTop = 62, tabsY = -30 },
    journal = { panelTop = 70, tabsY = -38 },
}
ns.PANEL_WIDTH = WIDTH - 24

local tabs, tabByKey = {}, {}
local window, current

-- key : identifiant ; label : texte du bouton ;
-- build(panel) : crée le contenu ; refresh(panel) : le met à jour.
function ns.RegisterTab(key, label, build, refresh)
    local tab = { key = key, label = label, build = build, refresh = refresh }
    tabs[#tabs + 1] = tab
    tabByKey[key] = tab
end

local function StyleTabButton(tab, selected)
    local b = tab.button
    local journal = ns.GetSkin() == "journal"
    if selected then
        b:LockHighlight()
    else
        b:UnlockHighlight()
    end
    b:SetNormalFontObject(ns.SkinFont(selected and "tabSelected" or "tab"))
    b:SetHighlightFontObject(ns.SkinFont("tabSelected"))
    -- Skin journal : onglet en cuir clair, plus foncé et souligné si choisi.
    for _, key in ipairs({ "Left", "Middle", "Right" }) do
        local texture = b[key]
        if type(texture) == "table" then texture:SetShown(not journal) end
    end
    b.leather:SetShown(journal)
    b.underline:SetShown(journal and selected)
    if journal then
        b.leather:SetColorTexture(0.42, 0.26, 0.10, selected and 0.38 or 0.16)
    end
end

local function RefreshCurrent()
    local tab = current and tabByKey[current]
    if tab and tab.panel and tab.refresh then
        tab.refresh(tab.panel)
    end
end

local function SelectTab(key)
    local tab = tabByKey[key] or tabs[1]
    current = tab.key
    if ns.db and ns.db.settings then
        ns.db.settings.lastTab = tab.key
    end
    if not tab.panel then
        local panel = CreateFrame("Frame", nil, window)
        panel:SetPoint("TOPLEFT", 12, -LAYOUT[ns.GetSkin()].panelTop)
        panel:SetPoint("BOTTOMRIGHT", -12, 12)
        tab.panel = panel
        tab.build(panel)
    end
    for _, t in ipairs(tabs) do
        if t.panel then t.panel:SetShown(t == tab) end
        StyleTabButton(t, t == tab)
    end
    RefreshCurrent()
end

local function CreateWindow()
    local f = CreateFrame("Frame", "DailyLogJournalFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnShow", RefreshCurrent)
    f:Hide()
    -- Échap ferme la fenêtre.
    table.insert(UISpecialFrames, f:GetName())
    if f.TitleText then
        f.TitleText:SetText("Daily Log Journal")
    end

    -- Décor du skin journal (Skin.lua) : parchemin, cadre de bois, titre
    -- en police de livre et filet ornemental. Les textures du modèle de
    -- cadre du jeu sont masquées tant que ce skin est actif.
    local templateRegions = { f:GetRegions() }
    local templateChildren = { f:GetChildren() }
    f.parchment = ns.CreateParchment(f, 4)
    local border = CreateFrame("Frame", nil, f, "BackdropTemplate")
    border:SetAllPoints()
    if border.SetBackdrop then
        border:SetBackdrop({ edgeFile = ns.WOOD_BORDER, edgeSize = 32 })
    end
    f.bookBorder = border
    f.bookTitle = ns.SkinText(f:CreateFontString(nil, "OVERLAY"), "title")
    f.bookTitle:SetPoint("TOP", 0, -12)
    f.bookTitle:SetText("Journal de bord")
    f.ornament = f:CreateTexture(nil, "ARTWORK")
    f.ornament:SetTexture("Interface\\QuestFrame\\UI-HorizontalBreak")
    f.ornament:SetSize(WIDTH - 120, 14)
    f.ornament:SetPoint("TOP", f.bookTitle, "BOTTOM", 0, 2)
    f.ornament:SetVertexColor(0.5, 0.33, 0.15)

    -- Rangée de boutons d'onglets sous la barre de titre.
    local gap = 4
    local width = math.floor((WIDTH - 24 - gap * (#tabs - 1)) / #tabs)
    for i, tab in ipairs(tabs) do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(width, 24)
        b:SetText(tab.label)
        b:SetScript("OnClick", function() SelectTab(tab.key) end)
        b.leather = b:CreateTexture(nil, "BACKGROUND")
        b.leather:SetAllPoints()
        b.underline = b:CreateTexture(nil, "ARTWORK")
        b.underline:SetColorTexture(0.47, 0.13, 0.05, 0.9)
        b.underline:SetPoint("BOTTOMLEFT", 6, 1)
        b.underline:SetPoint("BOTTOMRIGHT", -6, 1)
        b.underline:SetHeight(2)
        b.index = i
        tab.button = b
    end

    ns.OnSkinChanged(function(skin)
        local journal = skin == "journal"
        for _, region in ipairs(templateRegions) do
            if region ~= f.TitleText then region:SetShown(not journal) end
        end
        for _, child in ipairs(templateChildren) do
            if child ~= f.CloseButton then child:SetShown(not journal) end
        end
        if f.TitleText then f.TitleText:SetShown(not journal) end
        f.parchment:SetShown(journal)
        border:SetShown(journal)
        f.bookTitle:SetShown(journal)
        f.ornament:SetShown(journal)
        local layout = LAYOUT[skin]
        for _, tab in ipairs(tabs) do
            local b = tab.button
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 12 + (b.index - 1) * (width + gap), layout.tabsY)
            StyleTabButton(tab, tab.key == current)
            if tab.panel then
                tab.panel:ClearAllPoints()
                tab.panel:SetPoint("TOPLEFT", 12, -layout.panelTop)
                tab.panel:SetPoint("BOTTOMRIGHT", -12, 12)
            end
        end
    end)
    return f
end

function ns.GetMainWindow()
    return window
end

function ns.IsMainWindowShown()
    return window ~= nil and window:IsShown()
end

-- Ouvre la fenêtre sur l'onglet demandé (sinon le dernier utilisé).
function ns.ShowMainWindow(key)
    window = window or CreateWindow()
    window:Show()
    SelectTab(key or current or (ns.db and ns.db.settings.lastTab) or tabs[1].key)
end

-- Ferme la fenêtre si elle est ouverte sur cet onglet (ou si aucun
-- onglet n'est demandé), sinon l'ouvre sur cet onglet.
function ns.ToggleMainWindow(key)
    if window and window:IsShown() and (key == nil or key == current) then
        window:Hide()
    else
        ns.ShowMainWindow(key)
    end
end

-- Met à jour l'onglet affiché, si la fenêtre est ouverte.
function ns.RefreshMainWindow()
    if window and window:IsShown() then
        RefreshCurrent()
    end
end

function ns.GetCurrentTab()
    return current
end

-- Panneau d'un onglet (nil tant qu'il n'a jamais été ouvert).
function ns.GetTabPanel(key)
    return tabByKey[key] and tabByKey[key].panel
end

function ns.GetTabButton(key)
    return tabByKey[key] and tabByKey[key].button
end

-- Outils communs aux onglets -------------------------------------------------

-- Zone de texte défilante ; box:SetLines(lignes) remplace son contenu.
function ns.CreateScrollText(parent, top, bottom)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -(top or 0))
    scroll:SetPoint("BOTTOMRIGHT", -26, bottom or 4)
    local width = ns.PANEL_WIDTH - 40
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width, 1)
    scroll:SetScrollChild(content)
    local text = ns.SkinText(content:CreateFontString(nil, "OVERLAY", "GameFontHighlight"), "body")
    text:SetPoint("TOPLEFT")
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    text:SetSpacing(3)

    local box = { scroll = scroll, content = content, text = text }
    function box.SetLines(_, lines)
        text:SetText(table.concat(lines, "\n"))
        content:SetHeight(math.max(text:GetStringHeight(), 1))
    end
    return box
end

-- Case à cocher avec libellé.
function ns.CreateCheck(parent, label, onClick)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    local fs = ns.SkinText(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight"), "body")
    fs:SetPoint("LEFT", check, "RIGHT", 4, 0)
    fs:SetText(label)
    check.label = fs
    return check
end

-- Bouton standard.
function ns.CreateButton(parent, label, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end
