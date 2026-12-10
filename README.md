# Daily Log Journal (WoW Forever)

Addon de journal de bord pour WoW Forever : découpage du jeu en sessions,
temps forts, notes et todo list pour les sessions suivantes, et historique
sur toute la vie du personnage.

## État : v0.3.0, journal continu, temps forts, notes et todo list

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

## Notes et todo list pour les prochaines sessions

- Fenêtre « Journal : notes et todo » : saisie en haut (Entrée ou « + Todo » ajoute un todo, « + Note » une note), cases à cocher pour les todos, croix pour supprimer, bouton « Retirer les terminés ».
- Ouverture automatique au login (pas après un `/reload`) s'il reste au moins une note ou un todo non terminé, avec la date de la session précédente. Désactivable par la case « Ouvrir au login » ou `/journal auto`.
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

## Tests hors jeu

- `lua5.1 tests/simulation.lua` rejoue une session avec une API WoW factice (journal et résumé).
- `lua5.1 tests/notes_simulation.lua` teste les notes et la todo list.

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
| `/journal notes` | **La fenêtre « Journal : notes et todo »** s'ouvre avec la note et le todo. Vérifier qu'on peut cocher le todo, en ajouter un depuis la zone de saisie (touche Entrée), la déplacer et la fermer (croix ou Échap). |
| `/journal log` | Les dernières entrées du journal (au moins la zone où l'on se trouve). |
| `/journal resume` | Les temps forts de la session en cours. |

Jouer ensuite quelques minutes (rendre une quête, changer de zone, monter de niveau si possible), puis refaire `/journal resume` et `/journal log` : les événements doivent y apparaître.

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
