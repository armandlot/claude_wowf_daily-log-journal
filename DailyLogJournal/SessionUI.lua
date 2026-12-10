-- Daily Log Journal : onglets « Session » (temps forts d'une session,
-- navigation entre sessions) et « Journal » (journal continu, par pages).
local _, ns = ...

local REASONS = {
    logout = "terminée par une déconnexion",
    interrupted = "interrompue (plantage ou coupure)",
}

-- Onglet Session -------------------------------------------------------------

local shownSession   -- numéro de la session affichée ; nil = session en cours

local function Head(text)
    return ns.Ink("head", text)
end

-- Bilan d'or de la session précédente, en tête de la session en cours.
local function PreviousGoldLines(session)
    local sessions = ns.db.sessions
    local previous = sessions[session.id - 1]
    if session.stopTime or not previous then return {} end
    local _, _, net = ns.GoldTotals(previous)
    local lines = {
        Head(("Or de la session précédente (n°%d, %s) :"):format(previous.id,
            date("%d/%m à %H:%M", previous.startTime))),
    }
    for _, line in ipairs(ns.GoldLines(previous, ns.Ink)) do
        lines[#lines + 1] = "  " .. line
    end
    lines[#lines + 1] = ""
    return lines, net
end

local function SessionLines(session)
    local lines = PreviousGoldLines(session)
    for _, line in ipairs(ns.BuildSummary(session, true)) do
        lines[#lines + 1] = line
    end
    local start = session.start or {}
    lines[#lines + 1] = ""
    lines[#lines + 1] = Head(session.stopTime and "Or de cette session :" or "Or de la session en cours :")
    for _, line in ipairs(ns.GoldLines(session, ns.Ink)) do
        lines[#lines + 1] = "  " .. line
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = ("%s niveau %s, %s"):format(Head("Départ :"),
        tostring(start.level or "?"), start.zone or "?")
    if session.stopTime then
        lines[#lines + 1] = ("%s %s, %s"):format(Head("Fin :"),
            date("%d/%m/%Y à %H:%M", session.stopTime),
            REASONS[session.endReason] or session.endReason or "terminée")
    end

    local entries = ns.GetSessionEntries(session.id)
    lines[#lines + 1] = ""
    lines[#lines + 1] = Head(("Chronologie (%d) :"):format(#entries))
    for _, entry in ipairs(entries) do
        lines[#lines + 1] = ("  %s  %s"):format(date("%H:%M", entry.time), ns.FormatEntry(entry))
    end
    return lines
end

local function BuildSession(panel)
    local prev = ns.CreateButton(panel, "<", 30, function()
        local id = panel.sessionId
        if id and id > 1 then shownSession = id - 1; ns.RefreshMainWindow() end
    end)
    prev:SetPoint("TOPLEFT", 4, -2)
    local nextB = ns.CreateButton(panel, ">", 30, function()
        local id = panel.sessionId
        if id and id < #ns.db.sessions then shownSession = id + 1; ns.RefreshMainWindow() end
    end)
    nextB:SetPoint("LEFT", prev, "RIGHT", 4, 0)
    local currentB = ns.CreateButton(panel, "En cours", 80, function()
        shownSession = nil
        ns.RefreshMainWindow()
    end)
    currentB:SetPoint("LEFT", nextB, "RIGHT", 4, 0)
    panel.title = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontNormal"), "header")
    panel.title:SetPoint("LEFT", currentB, "RIGHT", 10, 0)
    panel.prev, panel.next, panel.current = prev, nextB, currentB
    panel.box = ns.CreateScrollText(panel, 32)
end

local function RefreshSession(panel)
    local sessions = ns.db.sessions
    local session = shownSession and sessions[shownSession]
        or ns.GetCurrentSession() or sessions[#sessions]
    if not session then
        panel.sessionId = nil
        panel.title:SetText("")
        panel.box:SetLines({ "Aucune session enregistrée." })
        return
    end
    panel.sessionId = session.id
    panel.title:SetText(("Session %d sur %d"):format(session.id, #sessions))
    panel.prev:SetEnabled(session.id > 1)
    panel.next:SetEnabled(session.id < #sessions)
    panel.box:SetLines(SessionLines(session))
end

ns.RegisterTab("session", "Session", BuildSession, RefreshSession)

-- Onglet Journal -------------------------------------------------------------

local PAGE_SIZE = 50
local page = 1   -- 1 = entrées les plus récentes

local function BuildJournal(panel)
    local newer = ns.CreateButton(panel, "< Plus récentes", 120, function()
        if page > 1 then page = page - 1; ns.RefreshMainWindow() end
    end)
    newer:SetPoint("TOPLEFT", 4, -2)
    local older = ns.CreateButton(panel, "Plus anciennes >", 120, function()
        if page < panel.pages then page = page + 1; ns.RefreshMainWindow() end
    end)
    older:SetPoint("LEFT", newer, "RIGHT", 4, 0)
    panel.title = ns.SkinText(panel:CreateFontString(nil, "OVERLAY", "GameFontNormal"), "header")
    panel.title:SetPoint("LEFT", older, "RIGHT", 10, 0)
    panel.newer, panel.older = newer, older
    panel.box = ns.CreateScrollText(panel, 32)
end

local function RefreshJournal(panel)
    local journal = ns.db.journal
    local total = #journal
    panel.pages = math.max(1, math.ceil(total / PAGE_SIZE))
    page = math.min(page, panel.pages)
    panel.newer:SetEnabled(page > 1)
    panel.older:SetEnabled(page < panel.pages)
    panel.title:SetText(("%d entrée(s), page %d/%d"):format(total, page, panel.pages))
    if total == 0 then
        panel.box:SetLines({ "Le journal est vide pour l'instant." })
        return
    end
    -- Du plus récent au plus ancien, avec le numéro de session.
    local lines = {}
    local first = total - (page - 1) * PAGE_SIZE
    for i = first, math.max(1, first - PAGE_SIZE + 1), -1 do
        local entry = journal[i]
        lines[#lines + 1] = ("%s  %s"):format(
            ns.Ink("dim", ("%s  s%s"):format(date("%d/%m/%Y %H:%M", entry.time),
                tostring(entry.session or "?"))),
            ns.FormatEntry(entry))
    end
    panel.box:SetLines(lines)
end

ns.RegisterTab("journal", "Journal", BuildJournal, RefreshJournal)
