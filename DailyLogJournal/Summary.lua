-- Daily Log Journal : résumé des temps forts d'une session,
-- construit à partir du journal continu.
local _, ns = ...

-- Nombre maximum d'éléments cités par rubrique avant « et N autres ».
local MAX_LISTED = 5

function ns.FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if h > 0 then
        return ("%d h %02d min"):format(h, m)
    end
    return ("%d min"):format(m)
end

function ns.SessionDuration(session)
    local stop = session.stopTime or ns.Now()
    return stop - session.startTime
end

-- 123456 -> "12 po 34 pa 56 pc"
function ns.FormatMoney(copper)
    copper = math.floor(math.abs(copper or 0))
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. " po" end
    if silver > 0 then parts[#parts + 1] = silver .. " pa" end
    if rest > 0 or #parts == 0 then parts[#parts + 1] = rest .. " pc" end
    return table.concat(parts, " ")
end

local function JoinLimited(items)
    if #items <= MAX_LISTED then
        return table.concat(items, ", ")
    end
    local shown = {}
    for i = 1, MAX_LISTED do
        shown[i] = items[i]
    end
    return ("%s et %d autre(s)"):format(table.concat(shown, ", "), #items - MAX_LISTED)
end

-- Texte d'une entrée du journal, pour /journal log.
function ns.FormatEntry(entry)
    local t = entry.type
    if t == "level" then
        return ("niveau %s atteint%s"):format(tostring(entry.level or "?"),
            entry.zone and (" à " .. entry.zone) or "")
    elseif t == "quest" then
        return ("quête rendue : %s"):format(entry.title or ("n°" .. tostring(entry.questID or "?")))
    elseif t == "loot" then
        local count = (entry.count or 1) > 1 and (" x" .. entry.count) or ""
        return ("butin : %s%s"):format(entry.link or "?", count)
    elseif t == "zone" then
        return ("nouvelle zone : %s"):format(entry.zone or "?")
    elseif t == "explore" then
        return ("découverte : %s%s"):format(entry.area or "?",
            entry.zone and (" (" .. entry.zone .. ")") or "")
    elseif t == "death" then
        local where = entry.subzone and (entry.subzone .. ", " .. (entry.zone or "?")) or (entry.zone or "?")
        return ("mort à %s"):format(where)
    end
    return tostring(t)
end

-- Regroupe les entrées d'une session par rubrique.
function ns.CollectHighlights(session)
    local h = {
        levels = {}, quests = {}, loot = {}, places = {}, deaths = {},
        questXP = 0,
    }
    for _, entry in ipairs(ns.GetSessionEntries(session.id)) do
        local t = entry.type
        if t == "level" then
            h.levels[#h.levels + 1] = entry.level
        elseif t == "quest" then
            h.quests[#h.quests + 1] = entry.title or ("n°" .. tostring(entry.questID or "?"))
            h.questXP = h.questXP + (entry.xp or 0)
        elseif t == "loot" then
            local count = (entry.count or 1) > 1 and (" x" .. entry.count) or ""
            h.loot[#h.loot + 1] = (entry.link or "?") .. count
        elseif t == "zone" then
            h.places[#h.places + 1] = entry.zone
        elseif t == "explore" then
            h.places[#h.places + 1] = entry.area
        elseif t == "death" then
            h.deaths[#h.deaths + 1] = entry.subzone or entry.zone or "?"
        end
    end
    return h
end

-- Lignes du résumé d'une session, prêtes à afficher. Avec withoutGold,
-- la ligne d'or est omise (l'onglet Session a son propre bloc d'or).
function ns.BuildSummary(session, withoutGold)
    local lines = {}
    local function add(fmt, ...)
        lines[#lines + 1] = select("#", ...) > 0 and fmt:format(...) or fmt
    end

    local status = session.stopTime and "" or ", en cours"
    add("Session n°%d du %s (%s%s)", session.id,
        date("%d/%m/%Y à %H:%M", session.startTime),
        ns.FormatDuration(ns.SessionDuration(session)), status)

    local h = ns.CollectHighlights(session)
    local any = false

    if #h.levels > 0 then
        any = true
        local from = session.start and session.start.level
        local to = h.levels[#h.levels]
        if from then
            add("  Niveau : %d → %d (+%d)", from, to, to - from)
        else
            add("  Niveau : %d atteint", to)
        end
    end
    if #h.quests > 0 then
        any = true
        add("  Quêtes rendues (%d) : %s", #h.quests, JoinLimited(h.quests))
    end
    if #h.loot > 0 then
        any = true
        add("  Butin remarquable (%d) : %s", #h.loot, JoinLimited(h.loot))
    end
    if #h.places > 0 then
        any = true
        add("  Zones découvertes (%d) : %s", #h.places, JoinLimited(h.places))
    end
    if #h.deaths > 0 then
        any = true
        add("  Morts (%d) : %s", #h.deaths, JoinLimited(h.deaths))
    end

    local gained, spent = ns.GoldTotals(session)
    if (gained > 0 or spent > 0) and not withoutGold then
        any = true
        add("  Or : %s", ns.GoldShortText(session))
        local detail = ns.GoldDetailText(session)
        if detail ~= "" then
            add("    dont %s", detail)
        end
    end

    if not any then
        add("  Aucun temps fort.")
    end
    return lines
end

function ns.PrintSummary(session)
    for i, line in ipairs(ns.BuildSummary(session)) do
        if i == 1 then
            ns.Print(line)
        else
            DEFAULT_CHAT_FRAME:AddMessage(line)
        end
    end
end

-- À la connexion, rappel des temps forts de la session précédente.
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(isInitialLogin)
    if not (isInitialLogin and ns.db and ns.db.settings.summaryOnLogin) then
        return
    end
    local sessions = ns.db.sessions
    local previous = sessions[#sessions - 1]
    if previous then
        C_Timer.After(5, function()
            ns.Print("rappel de votre dernière session :")
            ns.PrintSummary(previous)
        end)
    end
end)
