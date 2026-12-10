# Daily Log Journal (WoW Forever)

Addon de journal de bord pour WoW Forever : découpage du jeu en sessions,
temps forts, notes et todo list pour les sessions suivantes, et historique
sur toute la vie du personnage.

## État : squelette (v0.1.0)

- Découpage en sessions : une session commence à `PLAYER_LOGIN` et se termine à `PLAYER_LOGOUT`.
  - Un `/reload` ne coupe pas la session (détecté via `PLAYER_ENTERING_WORLD`).
  - Une session coupée sans déconnexion (plantage) est fermée au login suivant avec le statut « interrompue », datée de la dernière activité connue (à 60 s près).
- Données par personnage dans `DailyLogJournalDB` (`SavedVariablesPerCharacter`) : `sessions`, `notes`, `todos`.
- Commande `/journal` :
  - `/journal` : session en cours
  - `/journal sessions [n]` : n dernières sessions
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

## Tests hors jeu

`lua5.1 tests/notes_simulation.lua` (API WoW remplacées par des bouchons).

## Installation

Copier le dossier `DailyLogJournal/` dans `World of Warcraft/_forever_/Interface/AddOns/`
(adapter le nom du dossier de jeu selon l'installation).

Le fichier `DailyLogJournal_Forever.toc` cible `## Interface: 16001` (WoW Forever 1.60.1).
