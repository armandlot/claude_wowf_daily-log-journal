-- Daily Log Journal : noyau (espace de noms, base de données, événements)
local ADDON_NAME, ns = ...

ns.ADDON_NAME = ADDON_NAME
ns.DB_VERSION = 3

-- Préfixe coloré pour les messages dans le chat.
local PREFIX = "|cff66bbffJournal|r : "

function ns.Print(fmt, ...)
    local msg = select("#", ...) > 0 and fmt:format(...) or fmt
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

-- Réglages par défaut (modifiables plus tard par une interface).
ns.DEFAULT_SETTINGS = {
    -- Qualité minimale d'un objet ramassé pour figurer au journal :
    -- 0 gris, 1 blanc, 2 vert, 3 bleu (rare), 4 violet (épique), 5 légendaire.
    lootMinQuality = 3,
    -- Afficher le résumé de la session précédente à la connexion.
    summaryOnLogin = true,
    -- Bouton de la minimap : affiché, et sa position (angle en degrés).
    showMinimapButton = true,
    minimapAngle = 220,
    -- Encart des todos à l'écran (TodoTracker.lua).
    showTodoTracker = true,
    -- Apparence des fenêtres (Skin.lua) : "journal" (parchemin) ou "classic".
    skin = "journal",
}

-- Structure vide de la base de données par personnage.
-- Les notes et todos sont au niveau du compte (DailyLogJournalSharedDB,
-- Notes.lua) depuis la v0.7.0.
local function NewDB()
    return {
        version = ns.DB_VERSION,
        sessions = {},
        journal = {},    -- journal continu : une entrée par temps fort
        zonesSeen = {},  -- zones et sous-zones déjà visitées : [nom] = date
        settings = {},
    }
end

-- Charge ou crée la base sauvegardée, et la migre si besoin.
local function InitDB()
    if type(DailyLogJournalDB) ~= "table" then
        DailyLogJournalDB = NewDB()
    end
    local db = DailyLogJournalDB
    db.sessions = db.sessions or {}
    -- v3 : db.notes et db.todos (v0.6.0 et avant) sont déplacés dans la
    -- base partagée du compte au PLAYER_LOGIN (Notes.lua).
    -- v2 : journal continu, zones visitées, réglages.
    db.journal = db.journal or {}
    db.zonesSeen = db.zonesSeen or {}
    db.settings = db.settings or {}
    for key, value in pairs(ns.DEFAULT_SETTINGS) do
        if db.settings[key] == nil then
            db.settings[key] = value
        end
    end
    db.version = ns.DB_VERSION
    ns.db = db
end

function ns.Now()
    return GetServerTime and GetServerTime() or time()
end

-- Vrai si la valeur est une « valeur secrète » de Midnight, illisible
-- par les addons (cas des données de combat restreintes).
function ns.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

-- Cadre unique qui distribue les événements vers les fonctions inscrites.
-- Plusieurs fichiers peuvent écouter le même événement : les fonctions
-- sont appelées dans l'ordre d'inscription.
local frame = CreateFrame("Frame")
ns.events = {}

function ns.RegisterEvent(event, handler)
    local handlers = ns.events[event]
    if not handlers then
        handlers = {}
        ns.events[event] = handlers
        frame:RegisterEvent(event)
    end
    handlers[#handlers + 1] = handler
end

-- Comme ns.RegisterEvent, pour un événement qui peut ne pas exister dans
-- ce client : le jeu refuse l'inscription d'un événement inconnu par une
-- erreur, qu'on ignore ici. Renvoie vrai si l'inscription a réussi.
function ns.RegisterEventSafe(event, handler)
    if ns.events[event] then
        ns.RegisterEvent(event, handler)
        return true
    end
    if pcall(frame.RegisterEvent, frame, event) then
        ns.events[event] = { handler }
        return true
    end
    return false
end

frame:SetScript("OnEvent", function(_, event, ...)
    local handlers = ns.events[event]
    if handlers then
        for i = 1, #handlers do
            handlers[i](...)
        end
    end
end)

ns.RegisterEvent("ADDON_LOADED", function(name)
    if name ~= ADDON_NAME then return end
    InitDB()
end)
