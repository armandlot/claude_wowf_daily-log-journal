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
function UnitName() return "Arthas" end
function GetRealmName() return "Les Clairvoyants" end
function UnitClass() return "Paladin", "PALADIN" end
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
Check(#ns.GetTodos() == 2 and #ns.GetNotes() == 1, "2 todos et 1 note ajoutés")
Check(ns.GetNotes()[1].text == "Le forgeron de Comté-de-l'Or vend 100% moins cher", "texte nettoyé, % conservé")
Check(ns.GetTodos()[1].session == 1, "todo rattaché à la session 1")
Run("fait 1")
Check(ns.GetTodos()[1].done and ns.CountOpenTodos() == 1, "todo 1 coché")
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
Check(#ns.GetTodos() == 3 and todoPanel.input.text == "", "Entrée dans l'onglet Todo ajoute un todo")
Check(todoPanel.rows[3].shown and todoPanel.rows[3].text.text == "Monter cuisine à 150", "ligne affichée après ajout")
todoPanel.rows[2].check.checked = true
todoPanel.rows[2].check.scripts.OnClick(todoPanel.rows[2].check)
Check(ns.GetTodos()[2].done, "case cochée dans l'onglet")

-- Onglets : Notes, Session, Journal, Réglages.
ns.GetTabButton("note").scripts.OnClick()
local notePanel = ns.GetTabPanel("note")
Check(ns.GetCurrentTab() == "note" and notePanel.shown and not todoPanel.shown, "onglet Notes affiché seul")
notePanel.input.text = "Note depuis l'onglet"
notePanel.input.scripts.OnEnterPressed(notePanel.input)
Check(#ns.GetNotes() == 2 and notePanel.header.text == "Notes : 2", "Entrée dans l'onglet Notes ajoute une note")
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
Check(journalPanel.box.text.text:find("^|cff%x+[^\n]*mort à Elwynn") ~= nil, "onglet Journal rafraîchi, plus récent en premier")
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
Check(#ns.GetTodos() == 1, "todos terminés retirés")
Run("suppr note 1")
Check(#ns.GetNotes() == 1, "note supprimée")

-- Désactivation de l'ouverture auto.
Run("auto")
Check(not ns.ShouldShowNotesAtLogin(), "ouverture auto désactivée")
Run("auto")
Check(ns.ShouldShowNotesAtLogin(), "ouverture auto réactivée")
Run("help")

-- Encart des todos à l'écran (TodoTracker.lua).
local function FindFrame(name)
    for _, f in ipairs(frames) do if f.name == name then return f end end
end
local tracker = FindFrame("DailyLogJournalTodoTracker")
Check(tracker and tracker.shown, "encart affiché : un todo reste ouvert")
Check(tracker.title.text == "- Todo (1)", "titre de l'encart : 1 todo")
Run("todo Réparer l'armure")
Run("todo Vendre les gris")
Check(tracker.title.text == "- Todo (3)" and tracker.rows[3].shown
    and tracker.rows[3].text.text == "Vendre les gris", "ajout par commande : encart synchronisé")
-- Cocher dans l'encart, fenêtre fermée.
Check(not win.shown, "fenêtre du journal fermée")
local row = tracker.rows[2]
local target = row.todo
Check(target.text == "Réparer l'armure", "ligne 2 de l'encart = bon todo")
row.check.checked = true
row.check.scripts.OnClick(row.check)
Check(target.done and target.doneSession == 2, "case cochée dans l'encart : todo terminé")
Check(not win.shown, "la fenêtre reste fermée")
Check(tracker.title.text == "- Todo (2)" and not tracker.rows[3].shown
    and not tracker.rows[2].check.checked, "ligne cochée retirée de l'encart")
-- Synchronisation avec l'onglet Todo.
Run("notes")
ns.ShowMainWindow("todo")
Check(todoPanel.header.text == "Todo : 2 à faire sur 3", "onglet Todo à jour après coche dans l'encart")
todoPanel.rows[3].check.checked = true
todoPanel.rows[3].check.scripts.OnClick(todoPanel.rows[3].check)
Check(tracker.title.text == "- Todo (1)", "coche dans l'onglet : encart à jour")
todoPanel.rows[3].check.checked = false
todoPanel.rows[3].check.scripts.OnClick(todoPanel.rows[3].check)
Check(tracker.title.text == "- Todo (2)", "décocher dans l'onglet : la ligne revient")
ns.ToggleMainWindow()
-- Repli, déplacement, clic droit.
tracker.header.scripts.OnMouseDown(tracker.header)
tracker.header.scripts.OnClick(tracker.header, "LeftButton")
Check(ns.db.settings.trackerCollapsed and tracker.title.text == "+ Todo (2)"
    and not tracker.rows[1].shown, "clic gauche sur le titre : encart replié")
tracker.header.scripts.OnMouseDown(tracker.header)
tracker.header.scripts.OnClick(tracker.header, "LeftButton")
Check(not ns.db.settings.trackerCollapsed and tracker.rows[1].shown, "second clic : déplié")
tracker.header.scripts.OnMouseDown(tracker.header)
tracker.header.scripts.OnDragStart(tracker.header)
tracker.point = { "CENTER", UIParent, "CENTER", 120.4, -30.6 }
tracker.header.scripts.OnDragStop(tracker.header)
tracker.header.scripts.OnClick(tracker.header, "LeftButton")
local p = ns.db.settings.trackerPoint
Check(p and p[1] == "CENTER" and p[3] == 120 and p[4] == -31, "glisser : position sauvegardée")
Check(not ns.db.settings.trackerCollapsed, "le clic qui termine un glisser ne replie pas")
tracker.header.scripts.OnMouseDown(tracker.header)
tracker.header.scripts.OnClick(tracker.header, "RightButton")
Check(win.shown and ns.GetCurrentTab() == "todo", "clic droit : onglet Todo ouvert")
ns.ToggleMainWindow()
Run("encart reset")
Check(ns.db.settings.trackerPoint == nil and tracker.point[1] == "TOPRIGHT", "/journal encart reset")
-- Plus de MAX_ROWS todos.
for i = 1, 9 do ns.AddTodo("Todo en masse " .. i) end
Check(tracker.title.text == "- Todo (11)" and tracker.rows[8].shown and not tracker.rows[9]
    and tracker.more.shown and tracker.more.text:find("%+ 3 autre"), "au-delà de 8 lignes : « + 3 autre(s) »")
for i = #ns.GetTodos(), 4, -1 do ns.RemoveTodo(i) end
Check(tracker.title.text == "- Todo (2)" and not tracker.more.shown, "suppressions : encart à jour")
-- Réglage et commande.
Run("encart")
Check(not tracker.shown and ns.db.settings.showTodoTracker == false, "/journal encart masque l'encart")
ns.ShowMainWindow("settings")
Check(not settingsPanel.trackerCheck.checked, "case des réglages synchronisée")
settingsPanel.trackerCheck.checked = true
settingsPanel.trackerCheck.scripts.OnClick(settingsPanel.trackerCheck)
Check(tracker.shown and ns.db.settings.showTodoTracker, "réglage : encart réaffiché")
ns.ToggleMainWindow()
-- Tout terminé : l'encart se cache seul.
for _, todo in ipairs(ns.GetOpenTodos()) do ns.SetTodoDone(todo, true) end
Check(not tracker.shown, "aucun todo ouvert : encart caché")
ns.AddTodo("Nouveau todo")
Check(tracker.shown and tracker.title.text == "- Todo (1)", "nouveau todo : encart réapparu")


-- Skin journal (Skin.lua) et bilan d'or dans l'interface (v0.6.0).
Check(ns.db.settings.skin == "journal" and ns.GetSkin() == "journal", "skin journal par défaut")
Check(fonts.DailyLogJournalFont_title ~= nil and fonts.DailyLogJournalFont_body ~= nil, "polices du journal créées")
ns.ShowMainWindow("session")
Check(win.parchment[1].shown and win.bookBorder.shown and win.bookTitle.shown and win.ornament.shown,
    "fenêtre : parchemin, cadre, titre et filet affichés")
Check(ns.GetTabButton("session").leather.shown and ns.GetTabButton("session").underline.shown
    and not ns.GetTabButton("todo").underline.shown, "onglets en cuir, onglet choisi souligné")
Check(ns.GetTabButton("session").point[3] == -38,
    "disposition du skin journal (titre plus grand)")
Check(tracker.parchment[1].shown, "encart des todos sur parchemin")
Check(ns.Ink("head", "x") == "|cff7a1f0fx|r", "encre brune pour les titres")
-- Or : session 2 gagne et perd, puis session 3.
local s2 = ns.GetCurrentSession()
money = 10000; Fire("PLAYER_MONEY")
money = 7000; Fire("PLAYER_MONEY")
Check(s2.moneyGained == 10000 and s2.moneySpent == 3000, "or de la session 2 cumulé")
Fire("PLAYER_LOGOUT")
clock = clock + 86400
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD", true, false)
RunTimers()
ns.ShowMainWindow("session")
sessionPanel.current.scripts.OnClick()
local text = sessionPanel.box.text.text
Check(text:find("Or de la session précédente %(n°2") and text:find("%+1 po") and text:find("%-30 pa")
    and text:find("%+70 pa"), "onglet Session : or gagné, perdu et net de la session précédente")
Check(text:find("Bourse : 0 pc → 70 pa") ~= nil, "bourse début → fin de la session précédente")
sessionPanel.prev.scripts.OnClick()
text = sessionPanel.box.text.text
Check(sessionPanel.title.text == "Session 2 sur 3" and text:find("Or de cette session") and text:find("%+1 po"),
    "session plus ancienne : son bilan d'or reste visible")
ns.ShowNotesWindow(true)
Check(ns.GetTabPanel("todo").subtitle.text:find("%(or : %+70 pa%)") ~= nil, "rappel au login : or net de la session précédente")
-- Passage au skin classique par les réglages, puis retour par la commande.
ns.ShowMainWindow("settings")
Check(settingsPanel.skin.text == "Journal (parchemin)", "réglage : skin affiché")
settingsPanel.skin.scripts.OnClick()
Check(ns.db.settings.skin == "classic" and settingsPanel.skin.text == "Classique", "réglage : skin classique choisi")
Check(not win.parchment[1].shown and not win.bookBorder.shown and not ns.GetTabButton("session").leather.shown
    and ns.GetTabButton("session").point[3] == -30,
    "skin classique : décor masqué, disposition d'origine")
Check(not tracker.parchment[1].shown and ns.Ink("head", "x") == "|cffffd100x|r", "encart et couleurs classiques")
Run("skin journal")
Check(ns.GetSkin() == "journal" and win.parchment[1].shown and tracker.parchment[1].shown, "/journal skin journal")
Run("skin")
Check(ns.GetSkin() == "classic", "/journal skin bascule")
Run("skin journal")
print(("\n%d sortie(s) chat, %d échec(s)"):format(#output, failures))
os.exit(failures == 0 and 0 or 1)
