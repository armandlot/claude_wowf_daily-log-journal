-- Simulation hors jeu des notes, todos et de l'interface (fenêtre à onglets,
-- bouton de minimap) : lua5.1 tests/notes_simulation.lua
-- Les API WoW sont remplacées par des bouchons minimaux.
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
Minimap, GameTooltip = Stub(), Stub()
local cursor = { 500, 400 }
function GetCursorPosition() return cursor[1], cursor[2] end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) output[#output + 1] = msg end }
function GetServerTime() return clock end
function UnitLevel() return 10 end
function GetMoney() return 0 end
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

-- Charge les fichiers dans l'ordre du .toc, comme le jeu.
local TOC_FILES = {}
for line in io.lines("DailyLogJournal/DailyLogJournal_Forever.toc") do
    local file = line:match("^([%w_]+)%.lua%s*$")
    if file then TOC_FILES[#TOC_FILES + 1] = file end
end

local ns = {}
for _, file in ipairs(TOC_FILES) do
    assert(loadfile("DailyLogJournal/" .. file .. ".lua"))("DailyLogJournal", ns)
end
local eventFrame = frames[1]
local function Fire(event, ...) eventFrame.scripts.OnEvent(eventFrame, event, ...) end
local function Run(cmd) SlashCmdList.DAILYLOGJOURNAL(cmd) end
local function RunTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end

local failures = 0
local function Check(cond, label)
    print((cond and "ok   " or "ECHEC") .. "  " .. label)
    if not cond then failures = failures + 1 end
end

-- Session 1 : premier login, rien à afficher.
Fire("ADDON_LOADED", "DailyLogJournal")
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD", true, false)
RunTimers()
Check(ns.db.sessions[1] ~= nil, "session 1 créée (Sessions.lua toujours appelé)")
Check(not ns.ShouldShowNotesAtLogin(), "rien à afficher sans note ni todo")

Run("todo Acheter des sacs")
Run("todo Finir la quête des Murlocs")
Run("note   Le forgeron de Comté-de-l'Or vend 100% moins cher  ")
Check(#ns.db.todos == 2 and #ns.db.notes == 1, "2 todos et 1 note ajoutés")
Check(ns.db.notes[1].text == "Le forgeron de Comté-de-l'Or vend 100% moins cher", "texte nettoyé, % conservé")
Check(ns.db.todos[1].session == 1, "todo rattaché à la session 1")
Run("fait 1")
Check(ns.db.todos[1].done and ns.CountOpenTodos() == 1, "todo 1 coché")
Run("notes liste")
Fire("PLAYER_LOGOUT")

-- /reload : pas d'ouverture.
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD", false, true)
Check(#timers == 0, "pas d'ouverture après un /reload")
Fire("PLAYER_LOGOUT")

-- Session 2 : la fenêtre s'ouvre au login.
clock = clock + 86400
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD", true, false)
RunTimers()
local win
for _, f in ipairs(frames) do if f.name == "DailyLogJournalFrame" then win = f end end
Check(win and win.shown, "fenêtre ouverte au login de la session suivante")
Check(ns.GetCurrentTab() == "todo", "ouverte sur l'onglet Todo (un todo reste à faire)")
local todoPanel = ns.GetTabPanel("todo")
Check(todoPanel.subtitle.text:find("Laissé à la session du") ~= nil, "rappel de la session précédente")
Check(todoPanel.header.text == "Todo : 1 à faire sur 2", "en-tête de l'onglet Todo")

-- Saisie via l'onglet et suppression.
todoPanel.input.text = "Monter cuisine à 150"
todoPanel.input.scripts.OnEnterPressed(todoPanel.input)
Check(#ns.db.todos == 3 and todoPanel.input.text == "", "Entrée dans l'onglet Todo ajoute un todo")
Check(todoPanel.rows[3].shown and todoPanel.rows[3].text.text == "Monter cuisine à 150", "ligne affichée après ajout")
todoPanel.rows[2].check.checked = true
todoPanel.rows[2].check.scripts.OnClick(todoPanel.rows[2].check)
Check(ns.db.todos[2].done, "case cochée dans l'onglet")

-- Onglets : Notes, Session, Journal, Réglages.
ns.GetTabButton("note").scripts.OnClick()
local notePanel = ns.GetTabPanel("note")
Check(ns.GetCurrentTab() == "note" and notePanel.shown and not todoPanel.shown, "onglet Notes affiché seul")
notePanel.input.text = "Note depuis l'onglet"
notePanel.input.scripts.OnEnterPressed(notePanel.input)
Check(#ns.db.notes == 2 and notePanel.header.text == "Notes : 2", "Entrée dans l'onglet Notes ajoute une note")
ns.GetTabButton("session").scripts.OnClick()
local sessionPanel = ns.GetTabPanel("session")
Check(sessionPanel.title.text == "Session 2 sur 2" and sessionPanel.box.text.text:find("Session n°2") ~= nil, "onglet Session : session en cours")
sessionPanel.prev.scripts.OnClick()
Check(sessionPanel.title.text == "Session 1 sur 2", "onglet Session : session précédente")
ns.AddEntry("quest", { title = "Les Murlocs" })
ns.GetTabButton("journal").scripts.OnClick()
local journalPanel = ns.GetTabPanel("journal")
Check(journalPanel.box.text.text:find("quête rendue : Les Murlocs") ~= nil, "onglet Journal : entrée affichée")
ns.AddEntry("death", { zone = "Elwynn" })
Check(journalPanel.box.text.text:find("^|cff888888[^\n]*mort à Elwynn") ~= nil, "onglet Journal rafraîchi, plus récent en premier")
ns.GetTabButton("settings").scripts.OnClick()
local settingsPanel = ns.GetTabPanel("settings")
Check(settingsPanel.autoCheck.checked and settingsPanel.minimapCheck.checked, "réglages affichés")
settingsPanel.quality.scripts.OnClick()
Check(ns.db.settings.lootMinQuality == 4 and settingsPanel.quality.text:find("violet"), "qualité du butin modifiée")
Check(ns.db.settings.lastTab == "settings", "dernier onglet mémorisé")

-- Bouton de la minimap.
local mm
for _, f in ipairs(frames) do if f.name == "DailyLogJournalMinimapButton" then mm = f end end
Check(mm and mm.shown, "bouton de minimap créé au login")
mm.scripts.OnClick(mm, "LeftButton")
Check(not win.shown, "clic gauche ferme la fenêtre")
mm.scripts.OnClick(mm, "LeftButton")
Check(win.shown and ns.GetCurrentTab() == "settings", "clic gauche la rouvre sur le dernier onglet")
mm.scripts.OnClick(mm, "RightButton")
Check(win.shown and ns.GetCurrentTab() == "todo", "clic droit : onglet Todo")
mm.scripts.OnClick(mm, "RightButton")
Check(not win.shown, "second clic droit : fermeture")
mm.scripts.OnEnter(mm)
mm.scripts.OnDragStart(mm)
cursor = { 500, 500 }   -- curseur au-dessus du centre de la minimap
mm.scripts.OnUpdate()
mm.scripts.OnDragStop(mm)
Check(ns.db.settings.minimapAngle == 90 and mm.scripts.OnUpdate == nil, "glisser : angle 90° sauvegardé")
Check(math.abs(mm.point[4]) < 0.01 and math.abs(mm.point[5] - 80) < 0.01, "bouton replacé au-dessus de la minimap")
settingsPanel.minimapCheck.checked = false
settingsPanel.minimapCheck.scripts.OnClick(settingsPanel.minimapCheck)
Check(not mm.shown, "bouton caché par le réglage")
Run("minimap")
Check(mm.shown and ns.db.settings.showMinimapButton, "/journal minimap le réaffiche")
Run("ui")
Check(win.shown, "/journal ui ouvre la fenêtre")
DailyLogJournal_OnAddonCompartmentClick()
Check(not win.shown, "menu des addons : ouvre/ferme")
Run("notes")
Check(win.shown and (ns.GetCurrentTab() == "todo" or ns.GetCurrentTab() == "note"), "/journal notes ouvre Todo/Notes")
Run("notes")
Check(not win.shown, "/journal notes referme")
Run("nettoyer")
Check(#ns.db.todos == 1, "todos terminés retirés")
Run("suppr note 1")
Check(#ns.db.notes == 1, "note supprimée")

-- Désactivation de l'ouverture auto.
Run("auto")
Check(not ns.ShouldShowNotesAtLogin(), "ouverture auto désactivée")
Run("auto")
Check(ns.ShouldShowNotesAtLogin(), "ouverture auto réactivée")
Run("help")

print(("\n%d sortie(s) chat, %d échec(s)"):format(#output, failures))
os.exit(failures == 0 and 0 or 1)
