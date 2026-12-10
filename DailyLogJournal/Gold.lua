-- Daily Log Journal : suivi de l'or gagné et perdu, session par session.
-- Chaque variation de la bourse (PLAYER_MONEY) est ajoutée à la session en
-- cours : session.moneyGained, session.moneySpent (cuivre), et le détail par
-- source dans session.moneyBySource[source] = { gained = n, spent = n }.
-- La source est devinée d'après la fenêtre ouverte au moment du mouvement
-- (marchand, courrier, hôtel des ventes...) ou d'un événement récent
-- (quête rendue, butin) : c'est une estimation, « autre » sinon.
local _, ns = ...

-- Ordre d'affichage et libellés des sources.
ns.GOLD_SOURCES = {
    { "quest", "quêtes" },
    { "loot", "butin" },
    { "merchant", "marchand" },
    { "auction", "hôtel des ventes" },
    { "mail", "courrier" },
    { "trade", "échanges" },
    { "trainer", "entraîneurs" },
    { "taxi", "vols" },
    { "guildbank", "banque de guilde" },
    { "barber", "barbier" },
    { "other", "autre" },
}
local LABELS = {}
for _, item in ipairs(ns.GOLD_SOURCES) do LABELS[item[1]] = item[2] end

-- Délai (secondes) pendant lequel une fenêtre fermée ou un événement
-- (quête rendue, butin d'argent) reste la source probable d'un mouvement.
local GRACE = 2

local function Clock()
    return GetTime and GetTime() or ns.Now()
end

---------------------------------------------------------------------------
-- Contexte : quelle fenêtre est ouverte
---------------------------------------------------------------------------
local openContext                 -- source de la fenêtre ouverte
local recentContext, recentAt     -- dernière fenêtre fermée ou dernier événement

local function Open(source)
    openContext = source
end

local function Close(source)
    if openContext == source then
        openContext = nil
    end
    recentContext, recentAt = source, Clock()
end

local function Mark(source)
    recentContext, recentAt = source, Clock()
end

-- Source probable d'un mouvement d'or (delta en cuivre) qui arrive
-- maintenant. Une quête rendue ou un butin ne peuvent que rapporter.
local GAIN_ONLY = { quest = true, loot = true }
function ns.GuessGoldSource(delta)
    local age = recentAt and Clock() - recentAt
    local recent = age and age >= 0 and age <= GRACE and recentContext
    if recent and GAIN_ONLY[recent] and (delta or 0) > 0 then
        return recent
    end
    if openContext and not (GAIN_ONLY[openContext] and (delta or 0) < 0) then
        return openContext
    end
    if recent and not GAIN_ONLY[recent] then
        return recent
    end
    return "other"
end

-- Anciens événements, encore présents dans le client moderne.
local LEGACY = {
    merchant = { "MERCHANT_SHOW", "MERCHANT_CLOSED" },
    mail = { "MAIL_SHOW", "MAIL_CLOSED" },
    auction = { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" },
    trade = { "TRADE_SHOW", "TRADE_CLOSED" },
    trainer = { "TRAINER_SHOW", "TRAINER_CLOSED" },
    taxi = { "TAXIMAP_OPENED", "TAXIMAP_CLOSED" },
    guildbank = { "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED" },
    barber = { "BARBER_SHOP_OPEN", "BARBER_SHOP_CLOSE" },
    loot = { "LOOT_OPENED", "LOOT_CLOSED" },
}
for source, pair in pairs(LEGACY) do
    ns.RegisterEventSafe(pair[1], function() Open(source) end)
    ns.RegisterEventSafe(pair[2], function() Close(source) end)
end

-- Événements modernes (PLAYER_INTERACTION_MANAGER_FRAME_SHOW / HIDE).
local INTERACTIONS = {
    Merchant = "merchant", MailInfo = "mail", Auctioneer = "auction",
    TradePartner = "trade", Trainer = "trainer", TaxiNode = "taxi",
    GuildBanker = "guildbank", Barber = "barber",
}
local function InteractionSource(kind)
    local enum = Enum and Enum.PlayerInteractionType
    if not enum then return nil end
    for name, source in pairs(INTERACTIONS) do
        if enum[name] ~= nil and enum[name] == kind then return source end
    end
end
ns.RegisterEventSafe("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind)
    local source = InteractionSource(kind)
    if source then Open(source) end
end)
ns.RegisterEventSafe("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind)
    local source = InteractionSource(kind)
    if source then Close(source) end
end)

ns.RegisterEvent("QUEST_TURNED_IN", function() Mark("quest") end)
ns.RegisterEventSafe("CHAT_MSG_MONEY", function() Mark("loot") end)

---------------------------------------------------------------------------
-- Cumul par session
---------------------------------------------------------------------------
local lastMoney

-- Ajoute un mouvement (cuivre, positif = gain) à la session.
function ns.RecordMoney(session, delta, source)
    if delta == 0 then return end
    source = LABELS[source] and source or "other"
    session.moneyBySource = session.moneyBySource or {}
    local bucket = session.moneyBySource[source]
    if not bucket then
        bucket = { gained = 0, spent = 0 }
        session.moneyBySource[source] = bucket
    end
    if delta > 0 then
        session.moneyGained = (session.moneyGained or 0) + delta
        bucket.gained = bucket.gained + delta
    else
        session.moneySpent = (session.moneySpent or 0) - delta
        bucket.spent = bucket.spent - delta
    end
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    lastMoney = GetMoney()
end)

ns.RegisterEvent("PLAYER_MONEY", function()
    local money = GetMoney()
    if ns.IsSecret(money) then return end
    local session = ns.GetCurrentSession()
    if lastMoney and session then
        ns.RecordMoney(session, money - lastMoney, ns.GuessGoldSource(money - lastMoney))
    end
    lastMoney = money
    if ns.RefreshMainWindow then ns.RefreshMainWindow() end
end)

---------------------------------------------------------------------------
-- Lecture
---------------------------------------------------------------------------

-- Session terminée juste avant la session en cours (ou la dernière
-- session s'il n'y en a pas en cours).
function ns.GetPreviousSession()
    local sessions = ns.db.sessions
    if ns.GetCurrentSession() then
        return sessions[#sessions - 1]
    end
    return sessions[#sessions]
end

-- Totaux d'une session : gagné, perdu, net (cuivre).
function ns.GoldTotals(session)
    local gained, spent = session.moneyGained or 0, session.moneySpent or 0
    return gained, spent, gained - spent
end

-- Sources d'une session, dans l'ordre de ns.GOLD_SOURCES.
function ns.GoldBreakdown(session)
    local list = {}
    local by = session.moneyBySource or {}
    for _, item in ipairs(ns.GOLD_SOURCES) do
        local b = by[item[1]]
        if b and (b.gained > 0 or b.spent > 0) then
            list[#list + 1] = { key = item[1], label = item[2], gained = b.gained, spent = b.spent }
        end
    end
    return list
end

local function Signed(copper)
    return (copper < 0 and "-" or "+") .. ns.FormatMoney(copper)
end
ns.SignedMoney = Signed

-- Une ligne de bilan pour le chat : « +X gagnés, -Y perdus, net +Z ».
function ns.GoldShortText(session)
    local gained, spent, net = ns.GoldTotals(session)
    if gained == 0 and spent == 0 then
        return "aucun mouvement d'or"
    end
    return ("+%s gagnés, -%s perdus, net %s"):format(
        ns.FormatMoney(gained), ns.FormatMoney(spent), Signed(net))
end

-- « quêtes +2 po, marchand +50 pa / -3 po » (sources de la session).
function ns.GoldDetailText(session)
    local parts = {}
    for _, b in ipairs(ns.GoldBreakdown(session)) do
        local p = {}
        if b.gained > 0 then p[#p + 1] = "+" .. ns.FormatMoney(b.gained) end
        if b.spent > 0 then p[#p + 1] = "-" .. ns.FormatMoney(b.spent) end
        parts[#parts + 1] = b.label .. " " .. table.concat(p, " / ")
    end
    return table.concat(parts, ", ")
end

-- Bourse au début et à la fin de la session (fin = maintenant si en cours).
function ns.GoldPurse(session)
    local from = session.start and session.start.money
    local to = session.stop and session.stop.money
    if not session.stopTime then
        local money = GetMoney()
        if not ns.IsSecret(money) then to = money end
    end
    return from, to
end

-- Bloc détaillé pour l'onglet Session. ink(role, texte) colore le texte
-- selon l'apparence choisie (ns.Ink, Skin.lua).
function ns.GoldLines(session, ink)
    ink = ink or function(_, text) return text end
    local lines = {}
    local gained, spent, net = ns.GoldTotals(session)
    if gained == 0 and spent == 0 then
        lines[#lines + 1] = "Aucun mouvement d'or."
    else
        lines[#lines + 1] = ("Gagné : %s     Perdu : %s     Net : %s"):format(
        ink("gain", "+" .. ns.FormatMoney(gained)),
        ink("loss", "-" .. ns.FormatMoney(spent)),
        ink(net < 0 and "loss" or "gain", Signed(net)))
    end
    local from, to = ns.GoldPurse(session)
    if from and to then
        lines[#lines + 1] = ("Bourse : %s → %s"):format(ns.FormatMoney(from), ns.FormatMoney(to))
    end
    for _, b in ipairs(ns.GoldBreakdown(session)) do
        local p = {}
        if b.gained > 0 then p[#p + 1] = ink("gain", "+" .. ns.FormatMoney(b.gained)) end
        if b.spent > 0 then p[#p + 1] = ink("loss", "-" .. ns.FormatMoney(b.spent)) end
        lines[#lines + 1] = ("  %s : %s"):format(b.label, table.concat(p, "  "))
    end
    return lines
end

-- /journal or [n] : bilan d'or des n dernières sessions.
function ns.PrintGoldHistory(count)
    local sessions = ns.db.sessions
    if #sessions == 0 then
        ns.Print("aucune session enregistrée.")
        return
    end
    count = math.min(math.max(1, count or 10), #sessions)
    ns.Print("or des %d dernière(s) session(s) :", count)
    local total = 0
    for i = #sessions, #sessions - count + 1, -1 do
        local s = sessions[i]
        local _, _, net = ns.GoldTotals(s)
        total = total + net
        DEFAULT_CHAT_FRAME:AddMessage(("  n°%d  %s  %s%s"):format(s.id,
            date("%d/%m %H:%M", s.startTime), ns.GoldShortText(s),
            s.stopTime and "" or " (en cours)"))
    end
    DEFAULT_CHAT_FRAME:AddMessage(("  Total sur la période : %s"):format(Signed(total)))
end
