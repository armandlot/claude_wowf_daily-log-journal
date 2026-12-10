-- Daily Log Journal : journal continu de la vie du personnage.
--
-- Chaque temps fort est une entrée de ns.db.journal :
--   { time = <date serveur>, session = <id de session>, type = "...", ... }
-- Types : "level", "quest", "loot", "zone", "explore", "death".
--
-- Les entrées ne sont écrites qu'hors combat : un événement reçu en combat
-- est mis en attente et écrit à la sortie du combat (PLAYER_REGEN_ENABLED).
-- La session est retenue au moment de l'événement, pas à l'écriture.
local _, ns = ...

local pending = {}

local function InCombat()
    return (InCombatLockdown and InCombatLockdown())
        or (UnitAffectingCombat and UnitAffectingCombat("player"))
        or false
end

local function Store(entry)
    local journal = ns.db.journal
    journal[#journal + 1] = entry
    if ns.RefreshMainWindow then
        ns.RefreshMainWindow()
    end
end

local function Flush()
    if not ns.db or #pending == 0 then return end
    for i = 1, #pending do
        Store(pending[i])
    end
    wipe(pending)
end

-- Ajoute un temps fort au journal (ou le met en attente en combat).
-- data ne doit contenir que des valeurs lisibles (pas de valeur secrète).
function ns.AddEntry(entryType, data)
    if not ns.db then return end
    local entry = data or {}
    entry.type = entryType
    entry.time = entry.time or ns.Now()
    if entry.session == nil then
        local session = ns.GetCurrentSession and ns.GetCurrentSession()
        entry.session = session and session.id
    end
    if InCombat() then
        pending[#pending + 1] = entry
    else
        Store(entry)
    end
end

-- Entrées d'une session, dans l'ordre chronologique.
function ns.GetSessionEntries(sessionID)
    local result = {}
    local journal = ns.db.journal
    for i = 1, #journal do
        if journal[i].session == sessionID then
            result[#result + 1] = journal[i]
        end
    end
    return result
end

ns.RegisterEvent("PLAYER_REGEN_ENABLED", Flush)
-- Une déconnexion en combat ne doit pas perdre les entrées en attente.
ns.RegisterEvent("PLAYER_LOGOUT", Flush)
