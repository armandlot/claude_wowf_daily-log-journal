-- Daily Log Journal : noyau (espace de noms, base de données, événements)
local ADDON_NAME, ns = ...

ns.ADDON_NAME = ADDON_NAME
ns.DB_VERSION = 1

-- Préfixe coloré pour les messages dans le chat.
local PREFIX = "|cff66bbffJournal|r : "

function ns.Print(fmt, ...)
    local msg = select("#", ...) > 0 and fmt:format(...) or fmt
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

-- Structure vide de la base de données par personnage.
-- notes et todos sont réservés pour les prochaines étapes.
local function NewDB()
    return {
        version = ns.DB_VERSION,
        sessions = {},
        notes = {},
        todos = {},
    }
end

-- Charge ou crée la base sauvegardée, et la migre si besoin.
local function InitDB()
    if type(DailyLogJournalDB) ~= "table" then
        DailyLogJournalDB = NewDB()
    end
    local db = DailyLogJournalDB
    db.sessions = db.sessions or {}
    db.notes = db.notes or {}
    db.todos = db.todos or {}
    -- Emplacement des futures migrations : if (db.version or 0) < 2 then ... end
    db.version = ns.DB_VERSION
    ns.db = db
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
