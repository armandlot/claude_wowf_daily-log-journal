# Daily Log Journal (WoW Forever)

Addon de journal de bord pour WoW Forever : découpage du jeu en sessions,
temps forts, notes et todo list pour les sessions suivantes, et historique
sur toute la vie du personnage.

## État : v0.2.0, journal continu et temps forts

- Découpage en sessions : une session commence à `PLAYER_LOGIN` et se termine à `PLAYER_LOGOUT`.
  - Un `/reload` ne coupe pas la session (détecté via `PLAYER_ENTERING_WORLD`).
  - Une session coupée sans déconnexion (plantage) est fermée au login suivant avec le statut « interrompue », datée de la dernière activité connue (à 60 s près).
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

### Hypothèses à vérifier en jeu (WoW Forever 1.60.1)

- Les événements et fonctions ci-dessus existent dans le client Forever (API Mainline 12.x).
- Les messages de butin sont reconnus avec les chaînes du jeu (`LOOT_ITEM_SELF`, `LOOT_ITEM_SELF_MULTIPLE`, `LOOT_ITEM_PUSHED_SELF…`) : la langue du client n'a donc pas d'importance. Un message rendu « secret » par Midnight (en combat restreint) est ignoré.
- La qualité d'un objet est lue dans son lien (`|cnIQ4:`), sinon via `C_Item` ; si elle reste inconnue après 3 essais, l'objet n'est pas noté.
- Le titre d'une quête rendue vient de `C_QuestLog.GetTitleForQuestID`, sinon de la fenêtre de quête encore ouverte.
- « Zone découverte » = zone jamais visitée depuis l'installation de l'addon, plus les découvertes de carte du jeu. Les zones visitées avant l'installation reviendront donc une fois comme « nouvelles ».
- La cause d'une mort n'est pas notée : le journal de combat est restreint sous Midnight.
- Les entrées en attente pendant un combat sont perdues si le client plante avant la fin du combat.

## Tests hors jeu

`lua5.1 tests/simulation.lua` rejoue une session avec une API WoW factice.

## Installation

Copier le dossier `DailyLogJournal/` dans `World of Warcraft/_forever_/Interface/AddOns/`
(adapter le nom du dossier de jeu selon l'installation).

Le fichier `DailyLogJournal_Forever.toc` cible `## Interface: 16001` (WoW Forever 1.60.1).
