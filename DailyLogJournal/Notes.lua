-- Daily Log Journal : notes et todo list, partagées entre les personnages
-- du compte.
--
-- Les données sont au niveau du compte, dans DailyLogJournalSharedDB
-- (## SavedVariables), et non plus par personnage :
--   notes, todos : listes ordonnées, la plus ancienne en premier ;
--   characters   : personnages du compte qui ont lancé l'addon,
--                  [clé "Nom-Royaume"] = { name, realm, class, lastSeen } ;
--   nextId       : prochain identifiant d'élément.
-- Un élément (note ou todo) :
--   { id, text, created, author = clé, session = n° de session de l'auteur,
--     targets = nil (tous les personnages) ou { [clé] = true, ... },
--     todo seulement : done, doneTime, doneBy = clé, doneSession }
-- Un élément est affiché sur un personnage si targets est nil ou contient
-- sa clé. L'état « fait » d'un todo est dans l'élément lui-même : cocher
-- sur un personnage le coche pour tous.
-- Le jeu lit les SavedVariables au login et les écrit à la déconnexion :
-- un changement fait sur un personnage apparaît sur les autres à leur
-- prochaine connexion.
local _, ns = ...

local MAX_LENGTH = 255
ns.SHARED_DB_VERSION = 1

local me   -- clé du personnage connecté, connue à PLAYER_LOGIN

local function Now()
    return GetServerTime and GetServerTime() or time()
end

local function CurrentSessionId()
    local session = ns.GetCurrentSession and ns.GetCurrentSession()
    return session and session.id
end

local function Clean(text)
    text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #text > MAX_LENGTH then
        text = text:sub(1, MAX_LENGTH)
    end
    return text
end

-- Prévient la fenêtre et l'encart à l'écran que les données ont changé :
-- les deux restent ainsi synchronisés.
local function Changed()
    if ns.RefreshNotesWindow then
        ns.RefreshNotesWindow()
    end
    if ns.RefreshTodoTracker then
        ns.RefreshTodoTracker()
    end
end

-- Base partagée ---------------------------------------------------------------

local function InitSharedDB()
    if type(DailyLogJournalSharedDB) ~= "table" then
        DailyLogJournalSharedDB = {}
    end
    local shared = DailyLogJournalSharedDB
    shared.notes = shared.notes or {}
    shared.todos = shared.todos or {}
    shared.characters = shared.characters or {}
    shared.nextId = shared.nextId or 1
    shared.version = ns.SHARED_DB_VERSION
    ns.shared = shared
end

local function NextId()
    local id = ns.shared.nextId
    ns.shared.nextId = id + 1
    return id
end

function ns.CharacterKey()
    return me
end

local function ComputeCharacterKey()
    local name = UnitName("player")
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName())
        or (GetRealmName and GetRealmName() or ""):gsub("[%s%-]", "")
    if not name then return nil end
    return name .. "-" .. realm, name, realm
end

-- Inscrit le personnage connecté dans la liste du compte.
local function RegisterCharacter()
    local key, name, realm = ComputeCharacterKey()
    if not key then return end
    me = key
    local class
    if UnitClass then
        class = select(2, UnitClass("player"))
    end
    local entry = ns.shared.characters[key] or {}
    entry.name, entry.realm = name, realm
    entry.class = class or entry.class
    entry.lastSeen = Now()
    ns.shared.characters[key] = entry
end

-- Migration depuis la v0.6.0 : les notes et todos étaient rangés par
-- personnage (DailyLogJournalDB.notes / .todos). Ils passent dans la base
-- partagée, réservés au personnage qui les avait écrits : rien ne change
-- à l'écran, et on peut ensuite les partager. Rien n'est perdu.
local function MigrateCharacterData()
    local db = ns.db
    if not db or not me then return end
    local moved = 0
    for _, kind in ipairs({ "notes", "todos" }) do
        local old = db[kind]
        if type(old) == "table" then
            for _, item in ipairs(old) do
                item.id = NextId()
                item.author = me
                item.targets = { [me] = true }
                if item.done then item.doneBy = me end
                table.insert(ns.shared[kind], item)
                moved = moved + 1
            end
        end
        db[kind] = nil
    end
    if moved > 0 then
        ns.Print("%d note(s)/todo(s) de ce personnage déplacé(s) dans le journal partagé du compte "
            .. "(visibles sur ce personnage seulement ; bouton « Persos » pour les partager).", moved)
    end
end

-- Visibilité ---------------------------------------------------------------------

function ns.IsVisibleHere(item)
    return item.targets == nil or (me ~= nil and item.targets[me] == true)
end

local function Filter(list, all)
    local result = {}
    for _, item in ipairs(list) do
        if all or ns.IsVisibleHere(item) then result[#result + 1] = item end
    end
    return result
end

-- Notes / todos affichés sur ce personnage (all : y compris ceux réservés
-- à d'autres personnages).
function ns.GetNotes(all)
    return ns.shared and Filter(ns.shared.notes, all) or {}
end

function ns.GetTodos(all)
    return ns.shared and Filter(ns.shared.todos, all) or {}
end

function ns.GetOpenTodos()
    local list = {}
    for _, todo in ipairs(ns.GetTodos()) do
        if not todo.done then list[#list + 1] = todo end
    end
    return list
end

-- Personnages connus, triés par nom ; chacun : { key, name, realm, class }.
function ns.GetKnownCharacters()
    local list = {}
    for key, c in pairs(ns.shared and ns.shared.characters or {}) do
        list[#list + 1] = { key = key, name = c.name or key, realm = c.realm, class = c.class }
    end
    table.sort(list, function(a, b)
        if a.name == b.name then return a.key < b.key end
        return a.name < b.name
    end)
    return list
end

-- Nom court d'un personnage ; avec le royaume si deux personnages connus
-- portent le même nom.
function ns.CharacterName(key)
    local c = ns.shared and ns.shared.characters[key]
    local name = c and c.name or (key:match("^([^%-]+)") or key)
    for other, o in pairs(ns.shared and ns.shared.characters or {}) do
        if other ~= key and o.name == name then
            return key
        end
    end
    return name
end

-- Liste des clés ciblées (triée), ou nil si l'élément est pour tous.
function ns.GetTargetKeys(item)
    if item.targets == nil then return nil end
    local keys = {}
    for key in pairs(item.targets) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

-- Libellé court de la visibilité : « Tous », « Moi », un nom, « 3 persos ».
function ns.TargetsLabel(item)
    local keys = ns.GetTargetKeys(item)
    if not keys then return "Tous" end
    if #keys == 1 then
        return keys[1] == me and "Moi" or ns.CharacterName(keys[1])
    end
    return ("%d persos"):format(#keys)
end

-- Libellé long : « tous les personnages » ou « Arthas, Jaina ».
function ns.TargetsLongLabel(item)
    local keys = ns.GetTargetKeys(item)
    if not keys then return "tous les personnages" end
    local names = {}
    for i, key in ipairs(keys) do names[i] = ns.CharacterName(key) end
    return table.concat(names, ", ")
end

-- Change les personnages ciblés. targets : nil (tous) ou ensemble de clés.
-- Un ensemble vide est refusé (l'élément ne serait plus visible nulle part).
function ns.SetTargets(item, targets)
    if targets ~= nil then
        local copy, n = {}, 0
        for key, on in pairs(targets) do
            if on then copy[key] = true; n = n + 1 end
        end
        if n == 0 then return false end
        targets = copy
    end
    item.targets = targets
    Changed()
    return true
end

-- Coche / décoche un personnage dans le ciblage d'un élément. Partir de
-- « tous » coche d'abord tous les personnages connus ; si tous les
-- personnages connus sont cochés, l'élément redevient « tous » (et sera
-- donc aussi visible sur les futurs personnages).
function ns.ToggleTarget(item, key)
    local set = {}
    local known = ns.GetKnownCharacters()
    if item.targets == nil then
        for _, c in ipairs(known) do set[c.key] = true end
    else
        for k in pairs(item.targets) do set[k] = true end
    end
    set[key] = not set[key] or nil
    local all = true
    for _, c in ipairs(known) do
        if not set[c.key] then all = false end
    end
    if all then
        return ns.SetTargets(item, nil)
    end
    return ns.SetTargets(item, set)
end

-- Ajout, coche, suppression -------------------------------------------------------

local function NewItem(text, targets)
    return {
        id = NextId(), text = text, created = Now(), author = me,
        session = CurrentSessionId(), targets = targets,
    }
end

function ns.AddNote(text, targets)
    text = Clean(text)
    if text == "" or not ns.shared then return end
    local note = NewItem(text, targets)
    table.insert(ns.shared.notes, note)
    Changed()
    return note
end

function ns.AddTodo(text, targets)
    text = Clean(text)
    if text == "" or not ns.shared then return end
    local todo = NewItem(text, targets)
    todo.done = false
    table.insert(ns.shared.todos, todo)
    Changed()
    return todo
end

-- item : l'élément lui-même, ou son numéro dans la liste affichée ici.
local function Resolve(kind, item)
    if type(item) == "number" then
        local list = kind == "note" and ns.GetNotes() or ns.GetTodos()
        return list[item]
    end
    return item
end

local function RemoveFrom(list, item)
    for i = #list, 1, -1 do
        if list[i] == item then
            return table.remove(list, i)
        end
    end
end

function ns.SetTodoDone(todo, done)
    todo = Resolve("todo", todo)
    if not todo then return end
    todo.done = done and true or false
    todo.doneTime = todo.done and Now() or nil
    todo.doneBy = todo.done and me or nil
    todo.doneSession = todo.done and CurrentSessionId() or nil
    Changed()
    return todo
end

function ns.RemoveNote(note)
    note = Resolve("note", note)
    if not note then return end
    RemoveFrom(ns.shared.notes, note)
    Changed()
    return note
end

function ns.RemoveTodo(todo)
    todo = Resolve("todo", todo)
    if not todo then return end
    RemoveFrom(ns.shared.todos, todo)
    Changed()
    return todo
end

-- Supprime les todos terminés affichés sur ce personnage ; renvoie le
-- nombre supprimé.
function ns.ClearDoneTodos()
    local kept, removed = {}, 0
    for _, todo in ipairs(ns.shared.todos) do
        if todo.done and ns.IsVisibleHere(todo) then
            removed = removed + 1
        else
            kept[#kept + 1] = todo
        end
    end
    ns.shared.todos = kept
    Changed()
    return removed
end

function ns.CountOpenTodos()
    return #ns.GetOpenTodos()
end

-- Faut-il ouvrir la fenêtre au login ? Oui s'il reste au moins une note
-- ou un todo non terminé pour ce personnage, sauf si le joueur l'a désactivé.
function ns.ShouldShowNotesAtLogin()
    if ns.db.settings and ns.db.settings.showNotesAtLogin == false then
        return false
    end
    return #ns.GetNotes() > 0 or ns.CountOpenTodos() > 0
end

-- Commandes ----------------------------------------------------------------------

-- Liste dans le chat (utile sans interface ou pour copier).
function ns.PrintNotes()
    local notes, todos = ns.GetNotes(), ns.GetTodos()
    if #notes == 0 and #todos == 0 then
        ns.Print("aucune note ni todo. /journal note <texte> ou /journal todo <texte> pour en ajouter.")
        return
    end
    local function Who(item)
        return item.targets and (" (" .. ns.TargetsLongLabel(item) .. ")") or ""
    end
    if #notes > 0 then
        ns.Print("notes :")
        for i, note in ipairs(notes) do
            ns.Print("  %d. %s%s", i, note.text, Who(note))
        end
    end
    if #todos > 0 then
        ns.Print("todo (%d à faire) :", ns.CountOpenTodos())
        for i, todo in ipairs(todos) do
            ns.Print("  %d. [%s] %s%s", i, todo.done and "x" or " ", todo.text, Who(todo))
        end
    end
end

-- Trouve un personnage connu par son nom (ou « Nom-Royaume »), sans
-- tenir compte des majuscules.
function ns.FindCharacter(name)
    name = (name or ""):lower()
    if name == "moi" or name == "me" then return me end
    for _, c in ipairs(ns.GetKnownCharacters()) do
        if c.key:lower() == name or c.name:lower() == name then
            return c.key
        end
    end
end

-- /journal cible note|todo <n> tous|moi|Nom1,Nom2
local function HandleTargetCommand(rest)
    local kind, index, who = rest:match("^(%S+)%s+(%d+)%s*(.-)$")
    if kind ~= "note" and kind ~= "todo" then
        ns.Print("usage : /journal cible note|todo <n> tous|moi|Nom1,Nom2")
        return
    end
    local item = Resolve(kind, tonumber(index))
    if not item then
        ns.Print("%s introuvable. /journal notes liste pour voir les numéros.", kind)
        return
    end
    who = who:lower()
    if who == "" then
        ns.Print("%s %s : visible pour %s.", kind, index, ns.TargetsLongLabel(item))
        return
    end
    if who == "tous" or who == "all" then
        ns.SetTargets(item, nil)
    else
        local set = {}
        for name in who:gmatch("[^,%s]+") do
            local key = ns.FindCharacter(name)
            if not key then
                ns.Print("personnage inconnu : %s. /journal persos pour la liste.", name)
                return
            end
            set[key] = true
        end
        if not ns.SetTargets(item, set) then
            ns.Print("aucun personnage indiqué.")
            return
        end
    end
    ns.Print("« %s » : visible pour %s.", item.text, ns.TargetsLongLabel(item))
end

-- /journal persos [oublier <Nom>]
local function HandleCharactersCommand(rest)
    local forget = rest:match("^oublier%s+(%S+)$") or rest:match("^forget%s+(%S+)$")
    if forget then
        local key = ns.FindCharacter(forget)
        if not key or key == me then
            ns.Print("impossible d'oublier « %s ».", forget)
            return
        end
        ns.shared.characters[key] = nil
        ns.Print("%s retiré de la liste des personnages.", key)
        Changed()
        return
    end
    ns.Print("personnages du compte qui utilisent le journal :")
    for _, c in ipairs(ns.GetKnownCharacters()) do
        ns.Print("  %s%s", c.key, c.key == me and " (connecté)" or "")
    end
end

-- Sous-commandes de /journal. Renvoie true si la commande a été traitée.
function ns.HandleNotesCommand(cmd, rest)
    if cmd == "note" then
        if rest == "" then
            ns.ToggleNotesWindow("note")
        elseif ns.AddNote(rest) then
            ns.Print("note ajoutée (%d), visible sur tous les personnages.", #ns.GetNotes())
        end
    elseif cmd == "todo" then
        if rest == "" then
            ns.ToggleNotesWindow("todo")
        elseif ns.AddTodo(rest) then
            ns.Print("todo ajouté (%d), visible sur tous les personnages.", #ns.GetTodos())
        end
    elseif cmd == "notes" then
        if rest == "liste" or rest == "list" then
            ns.PrintNotes()
        else
            ns.ToggleNotesWindow()
        end
    elseif cmd == "fait" or cmd == "done" then
        local todo = ns.SetTodoDone(tonumber(rest) or 0, true)
        if todo then
            ns.Print("fait : %s", todo.text)
        else
            ns.Print("todo introuvable. /journal notes liste pour voir les numéros.")
        end
    elseif cmd == "suppr" or cmd == "del" then
        local kind, index = rest:match("^(%S+)%s+(%d+)$")
        index = tonumber(index)
        local removed
        if kind == "note" then
            removed = index and ns.RemoveNote(index)
        elseif kind == "todo" then
            removed = index and ns.RemoveTodo(index)
        end
        if removed then
            ns.Print("supprimé : %s", removed.text)
        else
            ns.Print("usage : /journal suppr note|todo <numéro>")
        end
    elseif cmd == "cible" or cmd == "pour" or cmd == "target" then
        HandleTargetCommand(rest)
    elseif cmd == "persos" or cmd == "chars" then
        HandleCharactersCommand(rest)
    elseif cmd == "nettoyer" or cmd == "clean" then
        ns.Print("%d todo(s) terminé(s) supprimé(s).", ns.ClearDoneTodos())
    elseif cmd == "auto" then
        ns.db.settings = ns.db.settings or {}
        local enabled = ns.db.settings.showNotesAtLogin == false
        ns.db.settings.showNotesAtLogin = enabled
        ns.Print("ouverture automatique au login : %s.", enabled and "activée" or "désactivée")
    else
        return false
    end
    return true
end

ns.NOTES_HELP = {
    "  /journal notes : ouvrir/fermer les onglets Todo et Notes",
    "  /journal notes liste : les afficher dans le chat",
    "  /journal note <texte> : ajouter une note (partagée avec tous les persos)",
    "  /journal todo <texte> : ajouter un todo (partagé avec tous les persos)",
    "  /journal fait <n> : cocher le todo n (coché pour tous les persos)",
    "  /journal suppr note|todo <n> : supprimer une note ou un todo",
    "  /journal cible note|todo <n> tous|moi|Nom1,Nom2 : choisir les persos qui le voient",
    "  /journal persos [oublier <Nom>] : personnages du compte",
    "  /journal nettoyer : supprimer les todos terminés",
    "  /journal auto : activer/désactiver l'ouverture au login",
}

ns.RegisterEvent("ADDON_LOADED", function(name)
    if name ~= ns.ADDON_NAME then return end
    InitSharedDB()
end)

-- Inscrit avant PLAYER_LOGIN de l'encart (TodoTracker.lua, plus loin dans
-- le .toc) : la clé du personnage est connue quand l'encart se construit.
ns.RegisterEvent("PLAYER_LOGIN", function()
    if not ns.shared then InitSharedDB() end
    RegisterCharacter()
    MigrateCharacterData()
end)

-- Ouverture au login (pas après un /reload). Léger délai pour laisser
-- l'interface finir de se charger.
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(isInitialLogin)
    if isInitialLogin and ns.db and ns.ShouldShowNotesAtLogin() then
        C_Timer.After(3, function()
            ns.ShowNotesWindow(true)
        end)
    end
end)
