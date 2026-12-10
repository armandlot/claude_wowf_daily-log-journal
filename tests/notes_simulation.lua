-- Simulation hors jeu des notes et todos : lua5.1 tests/notes_simulation.lua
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
        if k == "GetName" then return function(self) return self.name end end
        if k == "CreateFontString" then return function() return Stub() end end
        return function() end
    end })
end

function CreateFrame(_, name)
    local f = Stub(); f.name = name
    frames[#frames + 1] = f
    return f
end
UIParent, UISpecialFrames = Stub(), {}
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
local win = _G.DailyLogJournalNotesFrame
for _, f in ipairs(frames) do if f.name == "DailyLogJournalNotesFrame" then win = f end end
Check(win and win.shown, "fenêtre ouverte au login de la session suivante")
Check(win.subtitle.text:find("Laissé à la session du") ~= nil, "rappel de la session précédente")

-- Saisie via la fenêtre et suppression.
win.input.text = "Monter cuisine à 150"
win.input.scripts.OnEnterPressed(win.input)
Check(#ns.db.todos == 3 and win.input.text == "", "Entrée dans la fenêtre ajoute un todo")
Run("nettoyer")
Check(#ns.db.todos == 2, "todos terminés retirés")
Run("suppr note 1")
Check(#ns.db.notes == 0, "note supprimée")

-- Désactivation de l'ouverture auto.
Run("auto")
Check(not ns.ShouldShowNotesAtLogin(), "ouverture auto désactivée")
Run("auto")
Check(ns.ShouldShowNotesAtLogin(), "ouverture auto réactivée")
Run("help")

print(("\n%d sortie(s) chat, %d échec(s)"):format(#output, failures))
os.exit(failures == 0 and 0 or 1)
