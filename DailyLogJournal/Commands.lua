-- Daily Log Journal : commande /journal
local _, ns = ...

local FormatDuration = ns.FormatDuration
local SessionDuration = ns.SessionDuration

local function ShowCurrent()
    local session = ns.GetCurrentSession()
    if not session then
        ns.Print("aucune session en cours.")
        return
    end
    local start = session.start or {}
    ns.Print("session n°%d, commencée le %s (%s), niveau %s à %s.",
        session.id,
        date("%d/%m/%Y à %H:%M", session.startTime),
        FormatDuration(SessionDuration(session)),
        tostring(start.level or "?"),
        start.zone or "?")
end

local REASONS = {
    logout = "déconnexion",
    interrupted = "interrompue",
}

local function ShowHistory(count)
    local sessions = ns.db.sessions
    if #sessions == 0 then
        ns.Print("aucune session enregistrée.")
        return
    end
    count = math.min(math.max(1, count or 10), #sessions)
    ns.Print("%d dernière(s) session(s) sur %d :", count, #sessions)
    for i = #sessions, #sessions - count + 1, -1 do
        local s = sessions[i]
        local status = s.stopTime and (REASONS[s.endReason] or s.endReason or "terminée") or "en cours"
        ns.Print("  n°%d  %s  %s  (%s)",
            s.id,
            date("%d/%m/%Y %H:%M", s.startTime),
            FormatDuration(SessionDuration(s)),
            status)
    end
end

-- Résumé d'une session : la session n°id, sinon la session en cours,
-- sinon la dernière.
local function ShowSummary(id)
    local sessions = ns.db.sessions
    local session = id and sessions[id] or ns.GetCurrentSession() or sessions[#sessions]
    if not session then
        ns.Print("aucune session enregistrée.")
        return
    end
    ns.PrintSummary(session)
end

-- Dernières entrées du journal continu, toutes sessions confondues.
local function ShowLog(count)
    local journal = ns.db.journal
    if #journal == 0 then
        ns.Print("le journal est vide.")
        return
    end
    count = math.min(math.max(1, count or 15), #journal)
    ns.Print("%d dernière(s) entrée(s) du journal sur %d :", count, #journal)
    for i = #journal - count + 1, #journal do
        local entry = journal[i]
        DEFAULT_CHAT_FRAME:AddMessage(("  %s  %s"):format(
            date("%d/%m %H:%M", entry.time), ns.FormatEntry(entry)))
    end
end

local function ShowHelp()
    ns.Print("commandes :")
    ns.Print("  /journal : session en cours")
    ns.Print("  /journal sessions [n] : n dernières sessions (10 par défaut)")
    ns.Print("  /journal resume [n] : temps forts de la session n (en cours par défaut)")
    ns.Print("  /journal log [n] : n dernières entrées du journal (15 par défaut)")
    ns.Print("  /journal or [n] : or gagné et perdu des n dernières sessions (10 par défaut)")
    ns.Print("  /journal ui : ouvrir/fermer la fenêtre à onglets")
    ns.Print("  /journal skin [journal|classique] : apparence des fenêtres")
    ns.Print("  /journal minimap : afficher/cacher le bouton de la minimap")
    ns.Print("  /journal encart : afficher/cacher l'encart des todos à l'écran")
    ns.Print("  /journal encart reset : remettre l'encart à sa place par défaut")
    for _, line in ipairs(ns.NOTES_HELP) do
        ns.Print(line)
    end
    ns.Print("  /journal help : cette aide")
end

SLASH_DAILYLOGJOURNAL1 = "/journal"
SlashCmdList.DAILYLOGJOURNAL = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if not ns.db then
        ns.Print("base de données non chargée.")
    elseif cmd == "" then
        ShowCurrent()
    elseif cmd == "sessions" then
        ShowHistory(tonumber(rest))
    elseif cmd == "resume" or cmd == "résumé" then
        ShowSummary(tonumber(rest))
    elseif cmd == "log" then
        ShowLog(tonumber(rest))
    elseif cmd == "or" or cmd == "gold" then
        ns.PrintGoldHistory(tonumber(rest))
    elseif cmd == "skin" or cmd == "apparence" then
        rest = rest:lower()
        if rest == "classique" or rest == "classic" then
            ns.SetSkin("classic")
        elseif rest == "journal" then
            ns.SetSkin("journal")
        else
            ns.NextSkin()
        end
        ns.Print("apparence : %s.", ns.SkinLabel(ns.GetSkin()))
    elseif cmd == "ui" or cmd == "fenetre" or cmd == "fenêtre" then
        ns.ToggleMainWindow()
    elseif cmd == "minimap" then
        local s = ns.db.settings
        s.showMinimapButton = s.showMinimapButton == false
        ns.UpdateMinimapButton()
        ns.Print("bouton de la minimap : %s.", s.showMinimapButton and "affiché" or "caché")
    elseif cmd == "encart" or cmd == "tracker" then
        if rest == "reset" then
            ns.ResetTodoTrackerPosition()
            ns.Print("encart des todos remis à sa place par défaut.")
        else
            local shown = ns.ToggleTodoTracker()
            ns.Print("encart des todos : %s.", shown and "affiché (s'il reste un todo)" or "masqué")
        end
    elseif ns.HandleNotesCommand(cmd, rest) then
        -- traité par Notes.lua
    else
        ShowHelp()
    end
end
