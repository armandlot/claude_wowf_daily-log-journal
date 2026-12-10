-- Daily Log Journal : capture des temps forts.
-- Niveau, quêtes rendues, butin rare, zones, morts, or gagné ou dépensé.
local _, ns = ...

-- Renvoie nil à la place d'une valeur secrète (illisible par l'addon).
local function Readable(value)
    if ns.IsSecret(value) then
        return nil
    end
    return value
end

local function Location()
    local zone = Readable(GetRealZoneText()) or ""
    local subzone = Readable(GetSubZoneText()) or ""
    return zone ~= "" and zone or nil, subzone ~= "" and subzone or nil
end

---------------------------------------------------------------------------
-- Montée de niveau
---------------------------------------------------------------------------
ns.RegisterEvent("PLAYER_LEVEL_UP", function(level)
    level = tonumber(Readable(level))
    if not level then
        -- UnitLevel n'est pas encore à jour quand l'événement arrive.
        level = (UnitLevel("player") or 0) + 1
    end
    local zone = Location()
    ns.AddEntry("level", { level = level, zone = zone })
end)

---------------------------------------------------------------------------
-- Quêtes rendues
---------------------------------------------------------------------------
local function QuestTitle(questID)
    local title
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        title = Readable(C_QuestLog.GetTitleForQuestID(questID))
    end
    -- La fenêtre de récompense de quête est encore ouverte à ce moment.
    if (not title or title == "") and GetTitleText then
        title = Readable(GetTitleText())
    end
    if title == "" then
        title = nil
    end
    return title
end

ns.RegisterEvent("QUEST_TURNED_IN", function(questID, xpReward, moneyReward)
    questID = tonumber(Readable(questID))
    ns.AddEntry("quest", {
        questID = questID,
        title = questID and QuestTitle(questID),
        xp = tonumber(Readable(xpReward)),
        money = tonumber(Readable(moneyReward)),
    })
end)

---------------------------------------------------------------------------
-- Butin rare (messages de butin du joueur dans le chat)
---------------------------------------------------------------------------

-- Transforme une chaîne de format du jeu ("Vous recevez le butin : %s.")
-- en motif Lua qui capture ses arguments.
local function FormatToPattern(fmt)
    local pattern = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    pattern = pattern:gsub("%%%%%d+%%%$s", "(.+)")   -- %1$s
    pattern = pattern:gsub("%%%%%d+%%%$d", "(%%d+)") -- %2$d
    pattern = pattern:gsub("%%%%s", "(.+)")
    pattern = pattern:gsub("%%%%d", "(%%d+)")
    return "^" .. pattern .. "$"
end

-- Formats « multiple » d'abord, sinon « %s » avalerait aussi la quantité.
local LOOT_FORMATS = {
    "LOOT_ITEM_SELF_MULTIPLE",
    "LOOT_ITEM_PUSHED_SELF_MULTIPLE",
    "LOOT_ITEM_SELF",
    "LOOT_ITEM_PUSHED_SELF",
}
local lootPatterns

local function LootPatterns()
    if not lootPatterns then
        lootPatterns = {}
        for _, name in ipairs(LOOT_FORMATS) do
            local fmt = _G[name]
            if type(fmt) == "string" then
                lootPatterns[#lootPatterns + 1] = FormatToPattern(fmt)
            end
        end
    end
    return lootPatterns
end

-- Renvoie le lien et la quantité si le message est un butin du joueur.
local function ParseSelfLoot(message)
    for _, pattern in ipairs(LootPatterns()) do
        local link, count = message:match(pattern)
        if link then
            return link, tonumber(count) or 1
        end
    end
end

local function ItemQuality(link)
    -- Liens modernes : |cnIQ4:|Hitem:...
    local quality = tonumber(link:match("|cnIQ(%d+):"))
    if quality then
        return quality
    end
    if C_Item and C_Item.GetItemQualityByID then
        quality = C_Item.GetItemQualityByID(link)
    end
    if not quality then
        local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if getInfo then
            quality = select(3, getInfo(link))
        end
    end
    return tonumber(Readable(quality))
end

-- La qualité peut manquer si l'objet n'est pas encore en cache :
-- on réessaie quelques fois avant d'abandonner.
local function RecordLoot(link, count, when, tries)
    local quality = ItemQuality(link)
    if not quality then
        if tries < 3 then
            C_Timer.After(1, function() RecordLoot(link, count, when, tries + 1) end)
        end
        return
    end
    if quality >= (ns.db.settings.lootMinQuality or 3) then
        local zone = Location()
        ns.AddEntry("loot", {
            time = when.time,
            session = when.session,
            link = link,
            count = count,
            quality = quality,
            zone = zone,
        })
    end
end

ns.RegisterEvent("CHAT_MSG_LOOT", function(message)
    if not ns.db or ns.IsSecret(message) or type(message) ~= "string" then
        return
    end
    local link, count = ParseSelfLoot(message)
    if not link then return end
    local session = ns.GetCurrentSession()
    RecordLoot(link, count, { time = ns.Now(), session = session and session.id }, 0)
end)

---------------------------------------------------------------------------
-- Zones : première visite d'une zone, et découvertes de la carte
---------------------------------------------------------------------------
local function CheckZone()
    if not ns.db then return end
    local zone = Location()
    if zone and not ns.db.zonesSeen[zone] then
        ns.db.zonesSeen[zone] = ns.Now()
        ns.AddEntry("zone", { zone = zone })
    end
end

ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", CheckZone)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", CheckZone)

-- « Découverte : %s » et « Découverte : %s, %d points d'expérience gagnés ».
local explorePatterns

local function ParseExplore(message)
    if not explorePatterns then
        explorePatterns = {}
        for _, name in ipairs({ "ERR_ZONE_EXPLORED_XP", "ERR_ZONE_EXPLORED" }) do
            if type(_G[name]) == "string" then
                explorePatterns[#explorePatterns + 1] = FormatToPattern(_G[name])
            end
        end
    end
    for _, pattern in ipairs(explorePatterns) do
        local area, xp = message:match(pattern)
        if area then
            return area, tonumber(xp)
        end
    end
end

ns.RegisterEvent("UI_INFO_MESSAGE", function(_, message)
    if ns.IsSecret(message) or type(message) ~= "string" then return end
    local area, xp = ParseExplore(message)
    if area then
        local zone = Location()
        ns.AddEntry("explore", { area = area, zone = zone, xp = xp })
    end
end)

---------------------------------------------------------------------------
-- Morts
---------------------------------------------------------------------------
ns.RegisterEvent("PLAYER_DEAD", function()
    local zone, subzone = Location()
    ns.AddEntry("death", {
        zone = zone,
        subzone = subzone,
        level = Readable(UnitLevel("player")),
    })
end)

---------------------------------------------------------------------------
-- Or : cumul des gains et dépenses de la session (pas d'entrée au journal)
---------------------------------------------------------------------------
local lastMoney

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    lastMoney = GetMoney()
end)

ns.RegisterEvent("PLAYER_MONEY", function()
    local money = GetMoney()
    local session = ns.GetCurrentSession()
    if lastMoney and session then
        local delta = money - lastMoney
        if delta > 0 then
            session.moneyGained = (session.moneyGained or 0) + delta
        elseif delta < 0 then
            session.moneySpent = (session.moneySpent or 0) - delta
        end
    end
    lastMoney = money
end)

-- Pour les tests hors jeu.
ns._FormatToPattern = FormatToPattern
ns._ParseSelfLoot = ParseSelfLoot
