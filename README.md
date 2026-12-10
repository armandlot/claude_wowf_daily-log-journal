# Daily Log Journal (WoW Forever)

Addon de journal de bord pour WoW Forever : découpage du jeu en sessions,
temps forts, notes et todo list pour les sessions suivantes, et historique
sur toute la vie du personnage.

## État : squelette (v0.1.0)

- Découpage en sessions : une session commence à `PLAYER_LOGIN` et se termine à `PLAYER_LOGOUT`.
  - Un `/reload` ne coupe pas la session (détecté via `PLAYER_ENTERING_WORLD`).
  - Une session coupée sans déconnexion (plantage) est fermée au login suivant avec le statut « interrompue », datée de la dernière activité connue (à 60 s près).
- Données par personnage dans `DailyLogJournalDB` (`SavedVariablesPerCharacter`) : `sessions`, et `notes` / `todos` réservés pour la suite.
- Commande `/journal` :
  - `/journal` : session en cours
  - `/journal sessions [n]` : n dernières sessions
  - `/journal help` : aide

## Installation

Copier le dossier `DailyLogJournal/` dans `World of Warcraft/_forever_/Interface/AddOns/`
(adapter le nom du dossier de jeu selon l'installation).

Le fichier `DailyLogJournal_Forever.toc` cible `## Interface: 16001` (WoW Forever 1.60.1).
