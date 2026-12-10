# Daily Log Journal (WoW Forever)

Addon de journal de bord pour WoW Forever : découpage du jeu en sessions,
temps forts, notes et todo list pour les sessions suivantes, et historique
sur toute la vie du personnage.

## État : v0.5.0, encart des todos à l'écran, interface graphique (bouton minimap, fenêtre à onglets), journal continu, temps forts, notes et todo list

- Découpage en sessions : une session commence à `PLAYER_LOGIN` et se termine à `PLAYER_LOGOUT`.
  - Un `/reload` ne coupe pas la session (détecté via `PLAYER_ENTERING_WORLD`).
  - Une session coupée sans déconnexion (plantage) est fermée au login suivant avec le statut « interrompue », datée de la dernière activité connue (à 60 s près).
- Données par personnage dans `DailyLogJournalDB` (`SavedVariablesPerCharacter`) : `sessions`, `journal`, `notes`, `todos`, `settings`.
- Journal continu (`DailyLogJournalDB.journal`) sur toute la vie du personnage, une entrée par temps fort, rattachée à sa session :
  - montée de niveau (`PLAYER_LEVEL_UP`) ;
  - quête rendue (`QUEST_TURNED_IN`), avec titre, XP et or de la récompense ;
  - butin remarquable (`CHAT_MSG_LOOT`), qualité rare (bleu) ou mieux par défaut ;
  - zone visitée pour la première fois (`ZONE_CHANGED_NEW_AREA`) et découverte de la carte (« Découverte : … », `UI_INFO_MESSAGE`) ;
  - mort (`PLAYER_DEAD`), avec le lieu.
- Or : gains et dépenses cumulés par session (`PLAYER_MONEY`), sans entrée au journal.
- Écriture hors combat : un temps fort reçu en combat est mis en attente et écrit à la sortie du combat.
- Résumé des temps forts d'une session, construit à partir du journal ; rappel de la session précédente à la connexion.
- Commande `/journal` :
  - `/journal` : session en cours
  - `/journal sessions [n]` : n dernières sessions
  - `/journal resume [n]` : temps forts de la session n (en cours par défaut)
  - `/journal log [n]` : n dernières entrées du journal
  - `/journal help` : aide

## Interface graphique (v0.4.0)

- **Bouton sur la minimap** (icône de livre), sans bibliothèque externe :
  - clic gauche : ouvrir/fermer la fenêtre (sur le dernier onglet utilisé) ;
  - clic droit : ouvrir/fermer l'onglet Todo ;
  - glisser : déplacer le bouton autour de la minimap ; la position (angle) est sauvegardée par personnage dans `DailyLogJournalDB.settings.minimapAngle` ;
  - survol : session en cours, nombre de todos et de notes.
  - Le bouton peut être caché (onglet Réglages ou `/journal minimap`). L'addon apparaît aussi dans le menu des addons de la minimap (`AddonCompartmentFunc`).
- **Fenêtre « Daily Log Journal » à onglets** (déplaçable, Échap ferme) :
  - **Session** : temps forts de la session en cours, départ, fin et chronologie détaillée ; boutons `<` `>` pour parcourir les sessions précédentes, « En cours » pour revenir.
  - **Journal** : journal continu de toute la vie du personnage, du plus récent au plus ancien, par pages de 50, avec le numéro de session.
  - **Todo** et **Notes** : l'ancienne fenêtre notes et todo, séparée en deux onglets (même saisie, cases à cocher, croix, « Retirer les terminés »).
  - **Réglages** : ouverture au login, résumé dans le chat au login, bouton de minimap, qualité minimale du butin noté (vert, bleu, violet, orange).
- La fenêtre se met à jour toute seule quand un temps fort est écrit au journal (donc hors combat) ou qu'une note change.
- Ouverture au login : comme avant, mais dans la fenêtre à onglets, sur Todo s'il reste un todo à faire, sinon Notes.
- Nouvelles commandes : `/journal ui` (ouvrir/fermer la fenêtre), `/journal minimap` (afficher/cacher le bouton). Toutes les commandes précédentes restent ; `/journal notes`, `/journal note` et `/journal todo` sans texte ouvrent les onglets correspondants.

## Encart des todos à l'écran (v0.5.0)

- Petit cadre flottant, façon suivi de quêtes, qui liste les **todos non terminés** (8 lignes au plus, puis « + N autre(s) »). Il se cache tout seul quand il n'y a aucun todo ouvert et réapparaît dès qu'on en ajoute un.
- **Une case à cocher par ligne** : cocher termine le todo sans ouvrir la fenêtre du journal. La ligne disparaît de l'encart ; le todo reste dans l'onglet Todo, coché, avec sa date et sa session de réalisation.
- Encart et onglet Todo utilisent les mêmes données (`DailyLogJournalDB.todos`) : un ajout, une coche ou une suppression, d'un côté ou par commande, met l'autre à jour aussitôt.
- Titre de l'encart : clic gauche replie/déplie, clic droit ouvre l'onglet Todo, glisser déplace l'encart. La position est sauvegardée par personnage (`settings.trackerPoint`), l'état replié aussi (`settings.trackerCollapsed`).
- Position par défaut : en haut à droite, sous la minimap.
- Réglages : case « Encart des todos à l'écran » dans l'onglet Réglages, ou `/journal encart` (afficher/masquer) ; `/journal encart reset` remet l'encart à sa place par défaut.

## Notes et todo list pour les prochaines sessions

- Onglets Todo et Notes de la fenêtre principale : saisie en haut (Entrée ou le bouton « + Todo » / « + Note » ajoute à la liste de l'onglet), cases à cocher pour les todos, croix pour supprimer, bouton « Retirer les terminés ».
- Ouverture automatique au login (pas après un `/reload`) s'il reste au moins une note ou un todo non terminé, avec la date de la session précédente. Désactivable dans l'onglet Réglages ou par `/journal auto`.
- Commandes :
  - `/journal notes` : ouvrir/fermer la fenêtre ; `/journal notes liste` : tout afficher dans le chat
  - `/journal note <texte>`, `/journal todo <texte>` : ajouter
  - `/journal fait <n>` : cocher le todo n
  - `/journal suppr note|todo <n>` : supprimer
  - `/journal nettoyer` : retirer les todos terminés
  - `/journal auto` : activer/désactiver l'ouverture au login
- Chaque note/todo garde sa date de création et le numéro de session ; un todo coché garde sa date et sa session de réalisation (pour le journal sur la vie du personnage).

## Hypothèses à vérifier en jeu (WoW Forever 1.60.1)

- Les événements et fonctions ci-dessus existent dans le client Forever (API Mainline 12.x).
- Les messages de butin sont reconnus avec les chaînes du jeu (`LOOT_ITEM_SELF`, `LOOT_ITEM_SELF_MULTIPLE`, `LOOT_ITEM_PUSHED_SELF…`) : la langue du client n'a donc pas d'importance. Un message rendu « secret » par Midnight (en combat restreint) est ignoré.
- La qualité d'un objet est lue dans son lien (`|cnIQ4:`), sinon via `C_Item` ; si elle reste inconnue après 3 essais, l'objet n'est pas noté.
- Le titre d'une quête rendue vient de `C_QuestLog.GetTitleForQuestID`, sinon de la fenêtre de quête encore ouverte.
- « Zone découverte » = zone jamais visitée depuis l'installation de l'addon, plus les découvertes de carte du jeu. Les zones visitées avant l'installation reviendront donc une fois comme « nouvelles ».
- La cause d'une mort n'est pas notée : le journal de combat est restreint sous Midnight.
- Les entrées en attente pendant un combat sont perdues si le client plante avant la fin du combat.
- Interface (v0.4.0), à valider en jeu :
  - les modèles d'interface utilisés existent dans le client Forever : `BasicFrameTemplateWithInset`, `UIPanelButtonTemplate`, `UICheckButtonTemplate`, `UIPanelCloseButton`, `InputBoxTemplate`, `UIPanelScrollFrameTemplate` ;
  - le bouton de minimap est placé sur un cercle de rayon « demi-largeur de la minimap + 10 » : sur une minimap carrée ou redimensionnée par un autre addon, il peut flotter un peu à côté du bord ;
  - les textures du bouton (`Interface\Minimap\MiniMap-TrackingBorder`, `UI-Minimap-Background`, `UI-Minimap-ZoomButton-Highlight`, icône `INV_Misc_Book_09`) existent dans le client ;
  - les onglets sont des boutons simples en haut de la fenêtre (pas les onglets de Blizzard), pour ne dépendre d'aucun modèle d'onglet propre à une version ;
  - les liens d'objets du butin s'affichent en couleur dans les onglets Session et Journal mais ne sont pas cliquables ;
  - rien n'est protégé : la fenêtre et le bouton s'ouvrent aussi en combat, seul l'enregistrement au journal attend la fin du combat.
- Encart des todos (v0.5.0), à valider en jeu :
  - le modèle `BackdropTemplate` (fond sombre semi-transparent et bordure d'infobulle) existe dans le client Forever ; sinon l'encart s'affiche sans fond ;
  - position par défaut choisie à l'aveugle (en haut à droite, 90 px du bord, 260 px sous le haut de l'écran) : elle peut chevaucher le suivi des quêtes de Blizzard ou un autre addon ; il suffit de glisser le titre ;
  - l'encart reste visible en combat et cliquable (aucune action protégée) : dites-moi si vous préférez qu'il se cache en combat ;
  - la position est gardée dans la base de l'addon (`SetDontSavePosition`), pas dans le cache d'interface du jeu.

## Tests hors jeu

- `lua5.1 tests/simulation.lua` rejoue une session avec une API WoW factice (journal et résumé).
- `lua5.1 tests/notes_simulation.lua` teste les notes, la todo list et l'interface (onglets, bouton de minimap : clics, glisser, réglage) et l'encart des todos (coche depuis l'encart, synchronisation avec l'onglet, repli, glisser, réglage) avec des cadres factices : la logique est vérifiée, pas le rendu à l'écran.

## Installation

Copier le dossier `DailyLogJournal/` dans `World of Warcraft\_forever_\Interface\AddOns\`.

Le fichier `DailyLogJournal_Forever.toc` cible `## Interface: 16001` (WoW Forever 1.60.1).

## Premier test en jeu, pas à pas

Pas besoin d'être développeur : il suffit de copier un dossier et de taper quelques commandes dans le chat.

### 1. Récupérer l'addon

1. Sur la page GitHub du dépôt, bouton vert **Code**, puis **Download ZIP**.
2. Ouvrir le ZIP : dedans, il y a un dossier `DailyLogJournal` (celui qui contient `DailyLogJournal_Forever.toc` et les fichiers `.lua`). C'est **ce dossier-là** qu'on copie, pas le dossier du dépôt tout entier.

### 2. Le copier au bon endroit

1. Dans l'application Battle.net, choisir WoW Forever, roue dentée à côté du bouton Jouer, **Afficher dans l'Explorateur** (ou « Afficher dans le Finder » sur Mac).
2. Ouvrir `_forever_`, puis `Interface`, puis `AddOns`. Si `Interface` ou `AddOns` n'existe pas, le créer avec exactement ce nom.
3. Y coller le dossier `DailyLogJournal`. On doit obtenir :
   `..._forever_\Interface\AddOns\DailyLogJournal\DailyLogJournal_Forever.toc`
   Piège fréquent : un dossier en trop (`AddOns\DailyLogJournal\DailyLogJournal\...`). Dans ce cas l'addon n'apparaît pas dans la liste.

### 3. L'activer

1. Lancer WoW Forever. À l'écran de sélection des personnages, bouton **AddOns** en bas à gauche.
2. Vérifier que **Daily Log Journal** est dans la liste et coché.
3. S'il est marqué « obsolète » (out of date), cocher « Charger les AddOns obsolètes ». Cela ne devrait pas arriver : l'addon déclare la version 16001 du jeu.

### 4. Afficher les erreurs Lua (recommandé pour ce premier test)

Une fois en jeu, taper une seule fois : `/console scriptErrors 1` puis `/reload`.
Ainsi, si l'addon plante, une fenêtre d'erreur s'affiche au lieu d'échouer en silence. (Pour revenir comme avant plus tard : `/console scriptErrors 0`.)

### 5. Les premières vérifications

Entrer en jeu avec un personnage, puis dans le chat :

| Taper | Ce qu'on doit voir |
|---|---|
| `/journal help` | Une liste de commandes préfixée « Journal : » en bleu. **C'est le test le plus important** : si à la place le jeu ouvre autre chose (guide de l'aventurier, etc.) ou ne fait rien, la commande `/journal` est en conflit, me le signaler. |
| `/journal` | La session en cours : numéro, heure de début, niveau. |
| `/journal todo Vendre les sacs à l'HV` | Confirmation qu'un todo a été ajouté. |
| `/journal note Penser à la quête du Défias` | Confirmation qu'une note a été ajoutée. |
| `/journal notes` | **La fenêtre « Daily Log Journal »** s'ouvre sur l'onglet Todo (ou Notes). Vérifier qu'on peut cocher le todo, en ajouter un depuis la zone de saisie (touche Entrée), passer à l'onglet Notes, déplacer la fenêtre et la fermer (croix ou Échap). |
| `/journal log` | Les dernières entrées du journal (au moins la zone où l'on se trouve). |
| `/journal resume` | Les temps forts de la session en cours. |

Jouer ensuite quelques minutes (rendre une quête, changer de zone, monter de niveau si possible), puis refaire `/journal resume` et `/journal log` : les événements doivent y apparaître.

### 5 bis. Tester l'interface (nouveau en v0.4.0)

1. Un **bouton rond avec un livre** doit être collé au bord de la minimap (en bas à gauche par défaut). Le survoler : une bulle indique la session et le nombre de todos.
2. **Clic gauche** : la fenêtre à onglets s'ouvre ; nouveau clic gauche : elle se ferme.
3. **Clic droit** : la fenêtre s'ouvre sur l'onglet Todo.
4. Passer sur chaque onglet (Session, Journal, Todo, Notes, Réglages) : aucun ne doit être vide ou provoquer d'erreur Lua. Dans Session, essayer `<` et `>` s'il y a plusieurs sessions.
5. **Glisser le bouton** autour de la minimap, faire `/reload` : il doit rester à sa nouvelle place.
6. Dans Réglages, décocher « Bouton sur la minimap » : le bouton disparaît ; `/journal minimap` le fait revenir.
7. À me signaler : un bouton mal placé (trop loin du bord, caché derrière un autre), un texte qui dépasse, un onglet illisible, ou une capture de la fenêtre pour juger l'aspect.

### 5 ter. Tester l'encart des todos (nouveau en v0.5.0)

1. Ajouter deux todos (`/journal todo Acheter des sacs`, `/journal todo Vendre les gris`) : un **petit cadre « - Todo (2) »** apparaît en haut à droite, sous la minimap.
2. **Cocher une ligne** dans le cadre, fenêtre du journal fermée : la ligne disparaît et le titre passe à « Todo (1) ». Ouvrir `/journal notes` : le todo est coché dans l'onglet Todo.
3. Dans l'onglet Todo, décocher ce todo : il revient dans le cadre.
4. Clic gauche sur le titre du cadre : il se replie, puis se déplie. Clic droit : l'onglet Todo s'ouvre.
5. **Glisser le titre** pour déplacer le cadre, faire `/reload` : il doit rester à sa place. `/journal encart reset` le remet en haut à droite.
6. Cocher tous les todos : le cadre disparaît. `/journal encart` (ou la case dans Réglages) le masque ou le réaffiche.
7. À me signaler : un cadre qui chevauche le suivi des quêtes, un texte trop long qui déborde, ou une capture pour juger l'aspect.

### 6. Tester le rappel au login suivant

1. Laisser au moins un todo **non coché**.
2. Faire `/reload` : la fenêtre ne doit **pas** s'ouvrir toute seule (un /reload ne compte pas comme une nouvelle session) et `/journal` doit montrer la même session.
3. Revenir à l'écran des personnages (Menu, **Déconnexion**, ou `/logout`), puis rentrer avec **le même personnage**.
4. Attendu : la fenêtre de notes s'ouvre toute seule avec la date de la session précédente, et le chat affiche le résumé de la session précédente.
5. `/journal sessions` doit maintenant lister 2 sessions.

Les données sont propres à chaque personnage : un autre personnage aura un journal vide.

### 7. Si quelque chose ne va pas : quoi me renvoyer

- **Une fenêtre d'erreur Lua** : une capture d'écran de la fenêtre entière suffit. Le texte est encore mieux : le message commence par le nom d'un fichier (par exemple `DailyLogJournal/Notes.lua:42: ...`), le recopier tel quel avec les lignes en dessous.
- **Rien ne se passe** : dire quelle commande a été tapée, ce qui s'est affiché (ou non), et si l'addon apparaît bien coché dans la liste AddOns.
- **Optionnel, si on me le demande** : le fichier de sauvegarde `_forever_\WTF\Account\<COMPTE>\<Royaume>\<Personnage>\SavedVariables\DailyLogJournal.lua` (il n'est écrit qu'à la déconnexion ou au /reload).
