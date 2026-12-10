-- Daily Log Journal : commande /journal
local _, ns = ...

local function FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if h > 0 then
        return ("%d h %02d min"):format(h, m)
    end
    return ("%d min"):format(m)
end

local function SessionDuration(session)
    local stop = session.stopTime or (GetServerTime and GetServerTime() or time())
    return stop - session.startTime
end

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

local function ShowHelp()
    ns.Print("commandes :")
    ns.Print("  /journal : session en cours")
    ns.Print("  /journal sessions [n] : n dernières sessions (10 par défaut)")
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
    elseif ns.HandleNotesCommand(cmd, rest) then
        -- traité par Notes.lua
    else
        ShowHelp()
    end
end
