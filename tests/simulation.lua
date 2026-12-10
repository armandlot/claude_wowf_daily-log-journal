-- Simulation hors jeu : charge l'addon avec une API WoW factice et rejoue
-- une session. Lancer depuis la racine du dépôt : lua5.1 tests/simulation.lua
local clock = 1765360000
local state = { level = 10, money = 5000, zone = "Forêt d'Elwynn", sub = "Comté-de-l'Or", combat = false }
local handlers, timers, out = {}, {}, {}

function GetServerTime() return clock end
function UnitLevel() return state.level end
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
    and text:find("Zones découvertes %(3%)") and text:find("bilan %-6 pa 50 pc"), "résumé complet")
