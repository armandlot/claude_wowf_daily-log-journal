-- Simulation hors jeu du partage des notes et todos entre personnages
-- du compte (v0.7.0) : lua5.1 tests/shared_simulation.lua
-- Chaque « connexion » recharge l'addon ; la base du compte est conservée.
local output, timers, frames = {}, {}, {}
local clock = 1000000

local function Stub()
    local obj = { shown = false, checked = false, text = "", scripts = {} }
    return setmetatable(obj, { __index = function(t, k)
        if k == "TitleText" then return nil end
        if k == "Show" then return function(self) self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end end
        if k == "Hide" then return function(self) self.shown = false end end
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "SetShown" then return function(self, v) self.shown = v and true or false end end
        if k == "SetText" then return function(self, v) self.text = v end end
        if k == "GetText" then return function(self) return self.text end end
        if k == "SetChecked" then return function(self, v) self.checked = v and true or false end end
        if k == "GetChecked" then return function(self) return self.checked end end
        if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
        if k == "GetStringHeight" then return function() return 14 end end
        if k == "GetWidth" then return function() return 140 end end
        if k == "GetCenter" then return function() return 500, 400 end end
        if k == "GetEffectiveScale" then return function() return 1 end end
        if k == "SetPoint" then return function(self, ...) self.point = { ... } end end
        if k == "GetPoint" then return function(self) if self.point then return unpack(self.point) end end end
        if k == "SetEnabled" then return function(self, v) self.enabled = v end end
        if k == "GetName" then return function(self) return self.name end end
        if k == "CreateFontString" or k == "CreateTexture" then return function() return Stub() end end
        return function() end
    end })
end

function CreateFrame(_, name)
    local f = Stub(); f.name = name
    frames[#frames + 1] = f
    return f
end
UIParent, UISpecialFrames = Stub(), {}
local fonts = {}
function CreateFont(name) local f = Stub(); f.name = name; fonts[name] = f; _G[name] = f; return f end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
Minimap, GameTooltip = Stub(), Stub()
local cursor = { 500, 400 }
function GetCursorPosition() return cursor[1], cursor[2] end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) output[#output + 1] = msg end }
function GetServerTime() return clock end
function UnitLevel() return 10 end
money = 0
function GetMoney() return money end
function GetRealZoneText() return "Elwynn" end
-- Bouchons utilisés par le journal continu (Journal.lua, Tracking.lua).
function GetSubZoneText() return "" end
function InCombatLockdown() return false end
function UnitAffectingCombat() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
C_QuestLog = { GetTitleForQuestID = function(id) return "Quête " .. id end }
C_Item = { GetItemQualityByID = function() return nil end }
C_Timer = {
    After = function(_, fn) timers[#timers + 1] = fn end,
    NewTicker = function() end,
}
SlashCmdList = {}
date, time = os.date, os.time

-- Personnage connecté (modifiable entre deux « connexions »).
local player = { name = "Arthas", class = "PALADIN" }
function UnitName() return player.name end
function GetRealmName() return "Les Clairvoyants" end
function UnitClass() return player.class, player.class end
RAID_CLASS_COLORS = { PALADIN = { colorStr = "fff58cba" }, MAGE = { colorStr = "ff3fc7eb" } }

local TOC_FILES = {}
for line in io.lines("DailyLogJournal/DailyLogJournal_Forever.toc") do
    local file = line:match("^([%w_]+)%.lua%s*$")
    if file then TOC_FILES[#TOC_FILES + 1] = file end
end

-- Sauvegardes par personnage ; DailyLogJournalSharedDB (compte) reste en
-- mémoire d'une connexion à l'autre, comme le fichier du compte.
local perCharacter = {}
local ns, eventFrame
local function Fire(event, ...) eventFrame.scripts.OnEvent(eventFrame, event, ...) end
local function Run(cmd) SlashCmdList.DAILYLOGJOURNAL(cmd) end
local function RunTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
local function FindFrame(name)
    for i = #frames, 1, -1 do if frames[i].name == name then return frames[i] end end
end

-- Connexion d'un personnage : le jeu recharge l'addon de zéro.
local function Login(name, class)
    if ns then
        Fire("PLAYER_LOGOUT")
        perCharacter[player.name] = DailyLogJournalDB
    end
    player.name, player.class = name, class
    DailyLogJournalDB = perCharacter[name]
    frames = {}
    ns = {}
    for _, file in ipairs(TOC_FILES) do
        assert(loadfile("DailyLogJournal/" .. file .. ".lua"))("DailyLogJournal", ns)
    end
    eventFrame = frames[1]
    clock = clock + 3600
    Fire("ADDON_LOADED", "DailyLogJournal")
    Fire("PLAYER_LOGIN")
    Fire("PLAYER_ENTERING_WORLD", true, false)
    RunTimers()
end

local failures = 0
local function Check(cond, label)
    print((cond and "ok   " or "ECHEC") .. "  " .. label)
    if not cond then failures = failures + 1 end
end
local function Texts(list)
    local t = {}
    for i, item in ipairs(list) do t[i] = item.text end
    return table.concat(t, " | ")
end

-- 1. Migration : Arthas a des notes de la v0.6.0 rangées par personnage.
DailyLogJournalSharedDB = nil
perCharacter.Arthas = {
    version = 2, sessions = {}, journal = {}, zonesSeen = {}, settings = {},
    notes = { { text = "Ancienne note d'Arthas", created = 1, session = 1 } },
    todos = { { text = "Ancien todo fait", created = 1, session = 1, done = true, doneTime = 2 },
              { text = "Ancien todo ouvert", created = 1, session = 1, done = false } },
}
Login("Arthas", "PALADIN")
local shared = DailyLogJournalSharedDB
Check(shared and #shared.notes == 1 and #shared.todos == 2, "migration : notes et todos copiés dans la base du compte")
Check(ns.db.notes == nil and ns.db.todos == nil and ns.db.version == 3, "migration : anciennes listes retirées du personnage")
Check(Texts(ns.GetTodos()) == "Ancien todo fait | Ancien todo ouvert" and ns.GetTodos()[1].done,
    "migration : ordre et état conservés")
Check(ns.TargetsLabel(shared.notes[1]) == "Moi" and shared.todos[1].doneBy == "Arthas-LesClairvoyants",
    "migration : réservés au personnage d'origine")
Check(shared.characters["Arthas-LesClairvoyants"].class == "PALADIN", "personnage inscrit dans le compte")

-- 2. Par défaut, une note est partagée.
Run("note Banque de guilde : place libre")
Run("todo Farmer du tissu")
Check(shared.notes[2].targets == nil and ns.TargetsLabel(shared.notes[2]) == "Tous", "nouvelle note partagée par défaut")

-- 3. Jaina (autre perso) : voit les notes partagées, pas celles d'Arthas.
Login("Jaina", "MAGE")
Check(#ns.GetKnownCharacters() == 2, "Jaina inscrite : 2 personnages connus")
Check(Texts(ns.GetNotes()) == "Banque de guilde : place libre", "Jaina voit la note partagée, pas la note d'Arthas")
Check(Texts(ns.GetTodos()) == "Farmer du tissu", "Jaina voit le todo partagé seulement")
local win = FindFrame("DailyLogJournalFrame")
Check(win and win.shown and ns.GetCurrentTab() == "todo", "fenêtre ouverte au login sur la todo partagée")
local todoPanel = ns.GetTabPanel("todo")
Check(todoPanel.rows[1].target.text == "Tous" and not todoPanel.rows[2], "bouton « Tous » sur la ligne")

-- 4. État partagé : Jaina coche, Arthas le voit coché.
todoPanel.rows[1].check.checked = true
todoPanel.rows[1].check.scripts.OnClick(todoPanel.rows[1].check)
Check(shared.todos[3].done and shared.todos[3].doneBy == "Jaina-LesClairvoyants", "Jaina coche le todo partagé")

-- 5. Jaina réserve la note à elle-même via le sélecteur.
ns.ShowMainWindow("note")
local notePanel = ns.GetTabPanel("note")
notePanel.rows[1].target.scripts.OnClick(notePanel.rows[1].target)
local picker = FindFrame("DailyLogJournalTargetPicker")
Check(picker and picker.shown and picker.checks[0].checked, "sélecteur ouvert : « Tous » coché")
Check(picker.checks[1].label.text:find("Arthas") and picker.checks[2].label.text:find("Jaina.*%(vous%)"),
    "sélecteur : un personnage par ligne, couleur de classe")
picker.checks[1].checked = false
picker.checks[1].scripts.OnClick(picker.checks[1])   -- décoche Arthas
Check(shared.notes[2].targets and shared.notes[2].targets["Jaina-LesClairvoyants"]
    and not shared.notes[2].targets["Arthas-LesClairvoyants"], "Arthas décoché : note pour Jaina seule")
Check(not picker.checks[0].checked and notePanel.rows[1].target.text == "Moi", "bouton de la ligne : « Moi »")
picker.checks[2].checked = false
picker.checks[2].scripts.OnClick(picker.checks[2])   -- dernière case
Check(shared.notes[2].targets["Jaina-LesClairvoyants"], "impossible de décocher le dernier personnage")
picker.checks[0].checked = true
picker.checks[0].scripts.OnClick(picker.checks[0])
Check(shared.notes[2].targets == nil, "« Tous » recoché : note pour tous")
picker.checks[1].checked = false
picker.checks[1].scripts.OnClick(picker.checks[1])
picker.checks[1].checked = true
picker.checks[1].scripts.OnClick(picker.checks[1])
Check(shared.notes[2].targets == nil, "tous les personnages recochés : redevient « Tous »")
-- Jaina réserve la note à Arthas : elle disparaît de son interface.
Run("cible note 1 arthas")
Check(#ns.GetNotes() == 0 and not notePanel.rows[1].shown, "note réservée à Arthas : cachée chez Jaina")
Check(notePanel.empty.shown, "onglet Notes vide chez Jaina")
-- … mais Jaina peut l'afficher pour la réaffecter.
notePanel.othersCheck.checked = true
notePanel.othersCheck.scripts.OnClick(notePanel.othersCheck)
Check(notePanel.rows[1].shown and notePanel.rows[2].shown and notePanel.rows[1].text.text:find("autres persos"),
    "« Voir aussi ceux des autres persos » : lignes grisées")
Check(notePanel.header.text == "Notes : 0", "le compteur reste celui du personnage")
notePanel.othersCheck.checked = false
notePanel.othersCheck.scripts.OnClick(notePanel.othersCheck)
-- Un todo pour plusieurs personnages, par commande.
Run("todo Préparer le raid")
Run("cible todo 2 arthas,jaina")
Check(ns.TargetsLabel(shared.todos[4]) == "2 persos", "todo pour 2 personnages")
Run("todo Réservé à Jaina")
Run("cible todo 3 moi")
Check(#ns.GetOpenTodos() == 2, "Jaina : 2 todos ouverts")
Run("notes liste")
Run("persos")

-- 6. Retour sur Arthas.
Login("Arthas", "PALADIN")
Check(Texts(ns.GetNotes()) == "Ancienne note d'Arthas | Banque de guilde : place libre",
    "Arthas voit sa note et celle qui lui est réservée")
Check(Texts(ns.GetTodos()) == "Ancien todo fait | Ancien todo ouvert | Farmer du tissu | Préparer le raid",
    "Arthas ne voit pas le todo réservé à Jaina")
Check(ns.GetTodos()[3].done, "todo coché par Jaina : coché chez Arthas")
local tracker = FindFrame("DailyLogJournalTodoTracker")
Check(tracker.shown and tracker.title.text == "- Todo (2)", "encart : todos ouverts d'Arthas seulement")
-- Coche dans l'encart d'Arthas, puis vérification chez Jaina.
tracker.rows[2].check.checked = true
tracker.rows[2].check.scripts.OnClick(tracker.rows[2].check)
Check(shared.todos[4].done, "Arthas coche « Préparer le raid » dans l'encart")
Run("nettoyer")
Check(Texts(shared.todos) == "Ancien todo ouvert | Réservé à Jaina",
    "nettoyer : todos terminés retirés, todo réservé à Jaina conservé")
Login("Jaina", "MAGE")
Check(Texts(ns.GetTodos()) == "Réservé à Jaina", "Jaina : todos partagés terminés et retirés par Arthas")
Run("persos oublier arthas")
Check(#ns.GetKnownCharacters() == 1, "/journal persos oublier")

print(("\n%d sortie(s) chat, %d échec(s)"):format(#output, failures))
os.exit(failures == 0 and 0 or 1)
