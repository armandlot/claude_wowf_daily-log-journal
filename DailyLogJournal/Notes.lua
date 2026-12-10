-- Daily Log Journal : notes et todo list pour les prochaines sessions.
-- Données dans ns.db.notes et ns.db.todos (liste ordonnée, la plus ancienne en premier).
--   note : { text = "...", created = <time>, session = <id> }
--   todo : { text = "...", created = <time>, session = <id>, done = bool, doneTime = <time> }
local _, ns = ...

local MAX_LENGTH = 255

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

function ns.AddNote(text)
    text = Clean(text)
    if text == "" then return end
    local note = { text = text, created = Now(), session = CurrentSessionId() }
    table.insert(ns.db.notes, note)
    Changed()
    return note
end

function ns.AddTodo(text)
    text = Clean(text)
    if text == "" then return end
    local todo = { text = text, created = Now(), session = CurrentSessionId(), done = false }
    table.insert(ns.db.todos, todo)
    Changed()
    return todo
end

function ns.SetTodoDone(index, done)
    local todo = ns.db.todos[index]
    if not todo then return end
    todo.done = done and true or false
    todo.doneTime = todo.done and Now() or nil
    todo.doneSession = todo.done and CurrentSessionId() or nil
    Changed()
    return todo
end

function ns.RemoveNote(index)
    local note = table.remove(ns.db.notes, index)
    Changed()
    return note
end

function ns.RemoveTodo(index)
    local todo = table.remove(ns.db.todos, index)
    Changed()
    return todo
end

-- Supprime les todos terminés ; renvoie le nombre supprimé.
function ns.ClearDoneTodos()
    local kept, removed = {}, 0
    for _, todo in ipairs(ns.db.todos) do
        if todo.done then
            removed = removed + 1
        else
            kept[#kept + 1] = todo
        end
    end
    ns.db.todos = kept
    Changed()
    return removed
end

function ns.CountOpenTodos()
    local n = 0
    for _, todo in ipairs(ns.db.todos) do
        if not todo.done then n = n + 1 end
    end
    return n
end

-- Faut-il ouvrir la fenêtre au login ? Oui s'il reste au moins une note
-- ou un todo non terminé, sauf si le joueur l'a désactivé.
function ns.ShouldShowNotesAtLogin()
    if ns.db.settings and ns.db.settings.showNotesAtLogin == false then
        return false
    end
    return #ns.db.notes > 0 or ns.CountOpenTodos() > 0
end

-- Liste dans le chat (utile sans interface ou pour copier).
function ns.PrintNotes()
    local notes, todos = ns.db.notes, ns.db.todos
    if #notes == 0 and #todos == 0 then
        ns.Print("aucune note ni todo. /journal note <texte> ou /journal todo <texte> pour en ajouter.")
        return
    end
    if #notes > 0 then
        ns.Print("notes :")
        for i, note in ipairs(notes) do
            ns.Print("  %d. %s", i, note.text)
        end
    end
    if #todos > 0 then
        ns.Print("todo (%d à faire) :", ns.CountOpenTodos())
        for i, todo in ipairs(todos) do
            ns.Print("  %d. [%s] %s", i, todo.done and "x" or " ", todo.text)
        end
    end
end

-- Sous-commandes de /journal. Renvoie true si la commande a été traitée.
function ns.HandleNotesCommand(cmd, rest)
    if cmd == "note" then
        if rest == "" then
            ns.ToggleNotesWindow("note")
        elseif ns.AddNote(rest) then
            ns.Print("note ajoutée (%d).", #ns.db.notes)
        end
    elseif cmd == "todo" then
        if rest == "" then
            ns.ToggleNotesWindow("todo")
        elseif ns.AddTodo(rest) then
            ns.Print("todo ajouté (%d).", #ns.db.todos)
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
    "  /journal note <texte> : ajouter une note",
    "  /journal todo <texte> : ajouter un todo",
    "  /journal fait <n> : cocher le todo n",
    "  /journal suppr note|todo <n> : supprimer une note ou un todo",
    "  /journal nettoyer : supprimer les todos terminés",
    "  /journal auto : activer/désactiver l'ouverture au login",
}

-- Ouverture au login (pas après un /reload). Léger délai pour laisser
-- l'interface finir de se charger.
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(isInitialLogin)
    if isInitialLogin and ns.db and ns.ShouldShowNotesAtLogin() then
        C_Timer.After(3, function()
            ns.ShowNotesWindow(true)
        end)
    end
end)
