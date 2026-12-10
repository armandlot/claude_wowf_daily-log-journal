-- Daily Log Journal : onglet « Réglages ».
local _, ns = ...

local QUALITIES = {
    { 2, "|cff1eff00vert (inhabituel)|r" },
    { 3, "|cff0070ddbleu (rare)|r" },
    { 4, "|cffa335eeviolet (épique)|r" },
    { 5, "|cffff8000orange (légendaire)|r" },
}

local function QualityLabel(q)
    for _, item in ipairs(QUALITIES) do
        if item[1] == q then return item[2] end
    end
    return tostring(q)
end

local function NextQuality(q)
    for i, item in ipairs(QUALITIES) do
        if item[1] == q then
            return QUALITIES[i % #QUALITIES + 1][1]
        end
    end
    return 3
end

local function Build(panel)
    local s = function() return ns.db.settings end
    local y = 8
    local function Place(widget, extra)
        widget:SetPoint("TOPLEFT", 8, -y)
        y = y + 30 + (extra or 0)
    end

    local skinLabel = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontNormal"), "header")
    skinLabel:SetText("Apparence du journal :")
    Place(skinLabel, -6)
    panel.skin = ns.CreateButton(panel, "", 200, function()
        ns.NextSkin()
    end)
    Place(panel.skin, 6)

    panel.autoCheck = ns.CreateCheck(panel, "Ouvrir les notes et la todo au login (s'il en reste)",
        function(v) s().showNotesAtLogin = v end)
    Place(panel.autoCheck)

    panel.summaryCheck = ns.CreateCheck(panel, "Résumé de la session précédente dans le chat au login",
        function(v) s().summaryOnLogin = v end)
    Place(panel.summaryCheck)

    panel.minimapCheck = ns.CreateCheck(panel, "Bouton sur la minimap",
        function(v)
            s().showMinimapButton = v
            if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
        end)
    Place(panel.minimapCheck)

    panel.trackerCheck = ns.CreateCheck(panel, "Encart des todos à l'écran (s'il en reste)",
        function(v)
            s().showTodoTracker = v
            ns.RefreshTodoTracker()
        end)
    Place(panel.trackerCheck, 10)

    local label = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontNormal"), "header")
    label:SetText("Butin noté au journal à partir de la qualité :")
    Place(label, -6)
    panel.quality = ns.CreateButton(panel, "", 200, function()
        s().lootMinQuality = NextQuality(s().lootMinQuality)
        ns.RefreshMainWindow()
    end)
    Place(panel.quality, 20)

    local help = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), "bodySmall")
    help:SetWidth(ns.PANEL_WIDTH - 24)
    help:SetJustifyH("LEFT")
    help:SetText("Minimap : clic gauche ouvre ou ferme cette fenêtre, clic droit ouvre la todo, "
        .. "glisser le bouton le déplace autour de la minimap.\n"
        .. "Encart des todos : cocher une ligne la termine ; titre : clic gauche replie, "
        .. "clic droit ouvre la todo, glisser déplace.\n"
        .. "Or : /journal or [n] donne le bilan des n dernières sessions.\n"
        .. "Apparence : /journal skin [journal|classique].\n"
        .. "Commandes : /journal help. Le journal n'est écrit qu'hors combat : "
        .. "un temps fort reçu en combat est noté à la sortie du combat.")
    Place(help)
end

local function Refresh(panel)
    local s = ns.db.settings
    panel.autoCheck:SetChecked(s.showNotesAtLogin ~= false)
    panel.summaryCheck:SetChecked(s.summaryOnLogin and true or false)
    panel.minimapCheck:SetChecked(s.showMinimapButton ~= false)
    panel.trackerCheck:SetChecked(s.showTodoTracker ~= false)
    panel.quality:SetText(QualityLabel(s.lootMinQuality))
    panel.skin:SetText(ns.SkinLabel(ns.GetSkin()))
end

ns.RegisterTab("settings", "Réglages", Build, Refresh)
