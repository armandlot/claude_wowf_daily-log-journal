-- Daily Log Journal : apparence des fenêtres.
-- Deux skins : « journal » (vieux carnet : parchemin, cadre de bois, encre
-- brune, titres en police de livre) et « classic » (interface standard).
-- Tout vient du client WoW : polices Fonts\*, textures Interface\* et atlas
-- du jeu. Chaque élément a un repli : si une texture manque, une couleur
-- parchemin unie reste dessous ; si une police manque, celle du jeu reste.
-- Réglage : settings.skin ("journal" par défaut).
local _, ns = ...

ns.SKINS = {
    { "journal", "Journal (parchemin)" },
    { "classic", "Classique" },
}

-- Parchemin : atlas essayés dans l'ordre (vérifiés par C_Texture), puis
-- fichier, posé sur une couleur unie.
local PARCHMENT_ATLASES = { "QuestBG-Parchment", "parchment-background" }
local PARCHMENT_FILE = "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal"
local PARCHMENT_COLOR = { 0.86, 0.76, 0.58 }
local WOOD_BORDER = "Interface\\AchievementFrame\\UI-Achievement-WoodBorder"
local TOOLTIP_BG = "Interface\\Tooltips\\UI-Tooltip-Background"
local TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local BOOK_FONT = "Fonts\\MORPHEUS.TTF"

-- Encre : couleurs du texte (r, g, b) et codes de couleur par rôle.
local INK = {
    text = { 0.22, 0.13, 0.05 },
    title = { 0.33, 0.16, 0.04 },
    header = { 0.47, 0.13, 0.05 },
    dim = { 0.45, 0.37, 0.26 },
    tab = { 0.30, 0.18, 0.07 },
}
local CODES = {
    classic = { head = "ffd100", dim = "888888", gain = "40ff40", loss = "ff5555" },
    journal = { head = "7a1f0f", dim = "6b5a43", gain = "2e6b1f", loss = "8b1a1a" },
}

-- Polices par rôle : classique = objets du jeu ; journal = police, taille, encre.
local CLASSIC_FONTS = {
    body = "GameFontHighlight", bodySmall = "GameFontHighlightSmall",
    header = "GameFontNormal", title = "GameFontHighlight",
    dim = "GameFontDisable", dimSmall = "GameFontDisableSmall",
    input = "ChatFontNormal", tab = "GameFontNormal", tabSelected = "GameFontHighlight",
}
local JOURNAL_FONTS = {
    body = { false, 13, "text" }, bodySmall = { false, 11, "text" },
    header = { true, 16, "header" }, title = { true, 20, "title" },
    dim = { false, 12, "dim" }, dimSmall = { false, 10, "dim" },
    input = { false, 13, "text" }, tab = { true, 14, "tab" }, tabSelected = { true, 15, "header" },
}

function ns.GetSkin()
    local s = ns.db and ns.db.settings
    return (s and s.skin == "classic") and "classic" or "journal"
end

function ns.SkinLabel(name)
    for _, item in ipairs(ns.SKINS) do
        if item[1] == name then return item[2] end
    end
    return tostring(name)
end

-- Texte coloré selon le skin : role = head, dim, gain ou loss.
function ns.Ink(role, text)
    local code = CODES[ns.GetSkin()][role]
    return code and ("|cff" .. code .. text .. "|r") or text
end

-- Police de livre : Morpheus n'a que l'alphabet latin.
local function BookFont()
    local locale = GetLocale and GetLocale() or "frFR"
    if locale == "koKR" or locale == "zhCN" or locale == "zhTW" or locale == "ruRU" then
        return STANDARD_TEXT_FONT
    end
    return BOOK_FONT
end

-- Objets police du skin journal, créés à la première utilisation.
local journalFonts = {}
local function JournalFont(role)
    if journalFonts[role] ~= nil then return journalFonts[role] or nil end
    local def = JOURNAL_FONTS[role]
    if not (def and CreateFont) then
        journalFonts[role] = false
        return nil
    end
    local font = CreateFont("DailyLogJournalFont_" .. role)
    local base = _G[CLASSIC_FONTS[role]]
    if base then font:SetFontObject(base) end
    local path = def[1] and BookFont() or STANDARD_TEXT_FONT
    if path then pcall(font.SetFont, font, path, def[2], "") end
    local c = INK[def[3]]
    font:SetTextColor(c[1], c[2], c[3])
    font:SetShadowOffset(0, 0)
    journalFonts[role] = font
    return font
end

local function FontFor(role, skin)
    if skin == "journal" then
        local font = JournalFont(role)
        if font then return font end
    end
    return _G[CLASSIC_FONTS[role] or "GameFontHighlight"]
end

-- Objet police d'un rôle pour le skin actif (pour SetNormalFontObject...).
function ns.SkinFont(role)
    return FontFor(role, ns.GetSkin())
end

-- Applique une police (et sa couleur) à un FontString ou un EditBox.
local function ApplyFont(obj, role, skin)
    local font = FontFor(role, skin)
    if not font then return end
    obj:SetFontObject(font)
    if font.GetTextColor and obj.SetTextColor then
        local r, g, b = font:GetTextColor()
        if r then obj:SetTextColor(r, g, b) end
    end
    if font.GetShadowOffset and obj.SetShadowOffset then
        local x, y = font:GetShadowOffset()
        if x then obj:SetShadowOffset(x, y) end
    end
end

local texts, hooks = {}, {}

-- Inscrit un texte : sa police suit le skin, maintenant et à chaque changement.
function ns.SkinText(obj, role)
    texts[#texts + 1] = { obj, role }
    ApplyFont(obj, role, ns.GetSkin())
    return obj
end

-- Inscrit une fonction appelée avec le nom du skin à chaque application.
function ns.OnSkinChanged(fn)
    hooks[#hooks + 1] = fn
    fn(ns.GetSkin())
end

function ns.ApplySkin()
    local skin = ns.GetSkin()
    for _, item in ipairs(texts) do
        ApplyFont(item[1], item[2], skin)
    end
    for _, fn in ipairs(hooks) do
        fn(skin)
    end
    if ns.RefreshMainWindow then ns.RefreshMainWindow() end
    if ns.RefreshTodoTracker then ns.RefreshTodoTracker() end
end

function ns.SetSkin(name)
    ns.db.settings.skin = (name == "classic") and "classic" or "journal"
    ns.ApplySkin()
end

function ns.NextSkin()
    ns.SetSkin(ns.GetSkin() == "journal" and "classic" or "journal")
    return ns.GetSkin()
end

-- Briques de décor --------------------------------------------------------

-- Parchemin sur une texture : atlas du jeu si présent, sinon fichier, et
-- toujours une couleur unie dessous (base) au cas où rien ne s'affiche.
function ns.PaintParchment(base, tex)
    base:SetColorTexture(PARCHMENT_COLOR[1], PARCHMENT_COLOR[2], PARCHMENT_COLOR[3], 1)
    local getAtlas = C_Texture and C_Texture.GetAtlasInfo
    if getAtlas then
        for _, atlas in ipairs(PARCHMENT_ATLASES) do
            if getAtlas(atlas) then
                tex:SetAtlas(atlas)
                return "atlas:" .. atlas
            end
        end
    end
    tex:SetTexture(PARCHMENT_FILE)
    tex:SetVertexColor(1, 0.97, 0.9)
    return "file"
end

-- Crée sur un cadre les couches du parchemin (masquées par défaut).
function ns.CreateParchment(frame, inset)
    inset = inset or 0
    local base = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    base:SetPoint("TOPLEFT", inset, -inset)
    base:SetPoint("BOTTOMRIGHT", -inset, inset)
    local tex = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    tex:SetAllPoints(base)
    tex:SetAlpha(0.9)
    ns.PaintParchment(base, tex)
    local layers = { base, tex }
    function layers.SetShown(_, shown)
        base:SetShown(shown)
        tex:SetShown(shown)
    end
    layers:SetShown(false)
    return layers
end

ns.WOOD_BORDER = WOOD_BORDER
ns.TOOLTIP_BG = TOOLTIP_BG
ns.TOOLTIP_BORDER = TOOLTIP_BORDER
ns.INK = INK
