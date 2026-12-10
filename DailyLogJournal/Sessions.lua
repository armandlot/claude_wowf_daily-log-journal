-- Daily Log Journal : découpage du jeu en sessions.
-- Une session commence à PLAYER_LOGIN et se termine à PLAYER_LOGOUT.
-- Un /reload ne coupe pas la session : la session précédente est rouverte.
local _, ns = ...

-- Intervalle (secondes) de mise à jour de lastSeen, qui sert à dater
-- la fin d'une session coupée sans PLAYER_LOGOUT (plantage du client).
local HEARTBEAT = 60

local Now = ns.Now

-- Photo de l'état du personnage, prise au début et à la fin d'une session.
local function Snapshot()
    return {
        level = UnitLevel("player"),
        money = GetMoney(),
        zone = GetRealZoneText(),
    }
end

function ns.GetCurrentSession()
    local sessions = ns.db and ns.db.sessions
    local last = sessions and sessions[#sessions]
    if last and not last.stopTime then
        return last
    end
end

local function CloseSession(session, reason, stopTime)
    session.stopTime = stopTime or Now()
    session.endReason = reason
    session.stop = Snapshot()
end

-- Ferme une session restée ouverte (plantage, coupure) à sa dernière
-- date connue d'activité.
local function CloseInterruptedSession()
    local session = ns.GetCurrentSession()
    if session then
        session.stopTime = session.lastSeen or session.startTime
        session.endReason = "interrupted"
    end
end

local function StartSession()
    CloseInterruptedSession()
    local sessions = ns.db.sessions
    local now = Now()
    local session = {
        id = #sessions + 1,
        startTime = now,
        lastSeen = now,
        start = Snapshot(),
        reloads = 0,
        moneyGained = 0, -- cuivre gagné pendant la session (somme des hausses)
        moneySpent = 0,  -- cuivre dépensé pendant la session (somme des baisses)
        -- Les temps forts sont dans ns.db.journal, avec session = id.
    }
    sessions[#sessions + 1] = session
    return session
end

-- Après un /reload, PLAYER_LOGIN crée une nouvelle session alors qu'on
-- est toujours dans la même partie : on la supprime et on rouvre la
-- précédente, fermée par le PLAYER_LOGOUT déclenché par le /reload.
local function MergeReload()
    local sessions = ns.db.sessions
    local n = #sessions
    local current, previous = sessions[n], sessions[n - 1]
    if not (current and previous and previous.endReason == "logout") then
        return
    end
    sessions[n] = nil
    -- Les entrées du journal notées entre PLAYER_LOGIN et ici
    -- reviennent à la session rouverte.
    local journal = ns.db.journal
    for i = #journal, 1, -1 do
        local entry = journal[i]
        if entry.session == current.id then
            entry.session = previous.id
        elseif entry.session and entry.session < current.id then
            break
        end
    end
    previous.stopTime = nil
    previous.endReason = nil
    previous.stop = nil
    previous.lastSeen = Now()
    previous.reloads = (previous.reloads or 0) + 1
end

ns.RegisterEvent("PLAYER_LOGIN", function()
    StartSession()
    C_Timer.NewTicker(HEARTBEAT, function()
        local session = ns.GetCurrentSession()
        if session then
            session.lastSeen = Now()
        end
    end)
end)

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
    if isReloadingUi then
        MergeReload()
    end
end)

ns.RegisterEvent("PLAYER_LOGOUT", function()
    local session = ns.GetCurrentSession()
    if session then
        CloseSession(session, "logout")
    end
end)
