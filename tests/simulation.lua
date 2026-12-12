-- Simulation hors jeu : charge l'addon avec une API WoW factice et rejoue
-- une session. Lancer depuis la racine du dépôt : lua5.1 tests/simulation.lua
local clock = 1765360000
local state = { level = 10, money = 5000, zone = "Forêt d'Elwynn", sub = "Comté-de-l'Or", combat = false }
local handlers, timers, out = {}, {}, {}

function GetServerTime() return clock end
gameTime = 0
function GetTime() return gameTime end
function UnitLevel() return state.level end
function UnitName() return "Arthas" end
function GetRealmName() return "Les Clairvoyants" end
function GetMoney() return state.money end
function GetRealZoneText() return state.zone end
function GetSubZoneText() return state.sub end
function InCombatLockdown() return state.combat end
function UnitAffectingCombat() return state.combat end
date = os.date
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function issecretvalue(v) return v == "SECRET" end
C_Timer = { After = function(_, f) timers[#timers + 1] = f end, NewTicker = function() end }
C_QuestLog = { GetTitleForQuestID = function(id) return "Quête " .. id end }
C_Item = { GetItemQualityByID = function() return nil end }
LOOT_ITEM_SELF = "Vous recevez le butin : %s."
LOOT_ITEM_SELF_MULTIPLE = "Vous recevez le butin : %sx%d."
LOOT_ITEM_PUSHED_SELF = "Vous recevez l'objet : %s."
ERR_ZONE_EXPLORED = "Découverte : %s"
ERR_ZONE_EXPLORED_XP = "Découverte : %s, %d points d'expérience gagnés"
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) out[#out + 1] = m end }
SlashCmdList = {}
function CreateFrame()
    return {
        RegisterEvent = function(_, e) handlers[e] = true end,
        UnregisterEvent = function() end,
        SetScript = function(self, _, f) self.onEvent = f; _G.__frame = self end,
    }
end
local function fire(e, ...) __frame.onEvent(__frame, e, ...) end

-- Charge les fichiers dans l'ordre du .toc, comme le jeu.
local TOC_FILES = {}
for line in io.lines("DailyLogJournal/DailyLogJournal_Forever.toc") do
    local file = line:match("^([%w_]+)%.lua%s*$")
    if file then TOC_FILES[#TOC_FILES + 1] = file end
end

local ns = {}
for _, f in ipairs(TOC_FILES) do
    assert(loadfile("DailyLogJournal/" .. f .. ".lua"))("DailyLogJournal", ns)
end

local function check(cond, msg) if not cond then error("ÉCHEC : " .. msg, 2) end print("ok  " .. msg) end

fire("ADDON_LOADED", "DailyLogJournal")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)
check(#DailyLogJournalDB.journal == 1 and DailyLogJournalDB.journal[1].type == "zone", "première zone notée")

clock = clock + 600
fire("QUEST_TURNED_IN", 42, 1200, 350)
state.money = state.money + 350; fire("PLAYER_MONEY")
fire("PLAYER_LEVEL_UP", 11); state.level = 11
fire("CHAT_MSG_LOOT", "Vous recevez le butin : |cnIQ3:|Hitem:1234|h[Épée bleue]|h|r.")
fire("CHAT_MSG_LOOT", "Vous recevez le butin : |cnIQ1:|Hitem:2|h[Lin]|hx5.")
fire("CHAT_MSG_LOOT", "Bob reçoit le butin : |cnIQ4:|Hitem:9|h[Épique]|h|r.")
fire("UI_INFO_MESSAGE", 0, "Découverte : Mine de l'Écumeur, 45 points d'expérience gagnés")
check(#DailyLogJournalDB.journal == 5, "quête, niveau, butin bleu et découverte notés ; gris/blanc et butin d'autrui ignorés")

-- En combat : mise en attente, écriture à la sortie du combat.
state.combat = true
fire("CHAT_MSG_LOOT", "SECRET")
fire("PLAYER_DEAD")
check(#DailyLogJournalDB.journal == 5, "rien d'écrit en combat")
state.combat = false
fire("PLAYER_REGEN_ENABLED")
check(#DailyLogJournalDB.journal == 6 and DailyLogJournalDB.journal[6].type == "death", "mort écrite hors combat, message secret ignoré")

state.money = state.money - 1000; fire("PLAYER_MONEY")
state.zone = "Marche de l'Ouest"; fire("ZONE_CHANGED_NEW_AREA")
fire("ZONE_CHANGED_NEW_AREA")
check(#DailyLogJournalDB.journal == 7, "nouvelle zone notée une seule fois")

-- /reload : la session continue, les entrées restent rattachées.
fire("PLAYER_LOGOUT"); fire("ADDON_LOADED", "DailyLogJournal"); fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", false, true)
check(#DailyLogJournalDB.sessions == 1, "reload fusionné")

clock = clock + 3000
fire("PLAYER_LOGOUT")
fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD", true, false)
check(#DailyLogJournalDB.sessions == 2, "nouvelle session après déconnexion")
for _, f in ipairs(timers) do f() end

print("\n--- sortie chat ---")
SlashCmdList.DAILYLOGJOURNAL("resume 1")
SlashCmdList.DAILYLOGJOURNAL("log 3")
for _, l in ipairs(out) do print(l) end
local s = ns.BuildSummary(DailyLogJournalDB.sessions[1])
local text = table.concat(s, "\n")
check(text:find("Niveau : 10 → 11") and text:find("Quêtes rendues %(1%)") and text:find("Morts %(1%)")
    and text:find("Zones découvertes %(3%)") and text:find("net %-6 pa 50 pc"), "résumé complet")

-- Suivi de l'or (Gold.lua) : sources devinées et session précédente.
local s1 = DailyLogJournalDB.sessions[1]
check(s1.moneyGained == 350 and s1.moneySpent == 1000, "session 1 : 3 pa 50 pc gagnés, 10 pa perdus")
check(s1.moneyBySource.quest.gained == 350 and s1.moneyBySource.quest.spent == 0
    and s1.moneyBySource.other.spent == 1000, "gain de quête attribué aux quêtes, perte hors quête à « autre »")
local function move(delta) state.money = state.money + delta; fire("PLAYER_MONEY") end
gameTime = 200
fire("MERCHANT_SHOW"); move(2500); move(-12000); fire("MERCHANT_CLOSED")
gameTime = 210
fire("MAIL_SHOW"); move(50000); fire("MAIL_CLOSED")
gameTime = 220
fire("CHAT_MSG_MONEY", "Vous ramassez 12 pa."); move(1200)
gameTime = 230
fire("TAXIMAP_OPENED"); fire("TAXIMAP_CLOSED"); gameTime = 231; move(-80)
gameTime = 300
move(-5)
local s2 = DailyLogJournalDB.sessions[2]
local by = s2.moneyBySource
check(by.merchant.gained == 2500 and by.merchant.spent == 12000, "marchand : ventes et achats/réparations")
check(by.mail.gained == 50000 and by.loot.gained == 1200 and by.taxi.spent == 80 and by.other.spent == 5,
    "courrier, butin, vol, autre")
check(s2.moneyGained == 53700 and s2.moneySpent == 12085, "totaux de la session 2")
check(ns.GoldShortText(s2) == "+5 po 37 pa gagnés, -1 po 20 pa 85 pc perdus, net +4 po 16 pa 15 pc",
    "texte court du bilan")
check(ns.GoldDetailText(s2):find("^butin %+12 pa, marchand %+25 pa / %-1 po 20 pa, courrier %+5 po") ~= nil,
    "détail par source dans l'ordre")
-- Interaction moderne (PLAYER_INTERACTION_MANAGER_FRAME_SHOW).
Enum = { PlayerInteractionType = { Merchant = 5, Auctioneer = 21 } }
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 21); move(-300)
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 21)
check(by.auction and by.auction.spent == 300, "hôtel des ventes via l'événement moderne")
-- Session suivante : la session 2 devient « la précédente ».
clock = clock + 3600
fire("PLAYER_LOGOUT")
check(s2.stop.money == state.money, "bourse de fin notée")
local from, to = ns.GoldPurse(s2)
check(from == 4350 and to == state.money, "bourse début → fin")
out = {}
timers = {}
fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD", true, false)
for _, f in ipairs(timers) do f() end
local joined = table.concat(out, "\n")
check(ns.GetPreviousSession() == s2, "session précédente = session 2")
check(joined:find("rappel de votre dernière session") and joined:find("Or : %+5 po 37 pa gagnés"), "bilan d'or dans le rappel au login")
out = {}
SlashCmdList.DAILYLOGJOURNAL("or 3")
joined = table.concat(out, "\n")
print(joined)
check(joined:find("n°2 .* net %+4 po 13 pa 15 pc") and joined:find("n°1 .* net %-6 pa 50 pc")
    and joined:find("n°3 .*aucun mouvement d'or %(en cours%)") and joined:find("Total sur la période : %+4 po 6 pa 65 pc"),
    "/journal or : historique et total")
