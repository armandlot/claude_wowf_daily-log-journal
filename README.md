# Daily Log Journal (WoW Forever)

Addon de journal de bord pour WoW Forever : découpage du jeu en sessions,
temps forts, notes et todo list pour les sessions suivantes, et historique
sur toute la vie du personnage.

## État : v0.7.0, notes et todos partagés entre les personnages du compte, suivi de l'or par session, skin « journal » (parchemin), encart des todos à l'écran, interface graphique (bouton minimap, fenêtre à onglets), journal continu, temps forts, notes et todo list

- Découpage en sessions : une session commence à `PLAYER_LOGIN` et se termine à `PLAYER_LOGOUT`.
  - Un `/reload` ne coupe pas la session (détecté via `PLAYER_ENTERING_WORLD`).
  - Une session coupée sans déconnexion (plantage) est fermée au login suivant avec le statut « interrompue », datée de la dernière activité connue (à 60 s près).
- Données par personnage dans `DailyLogJournalDB` (`SavedVariablesPerCharacter`) : `sessions`, `journal`, `settings`.
- Notes et todos au niveau du compte dans `DailyLogJournalSharedDB` (`SavedVariables`), partagés entre les personnages (voir « Notes et todos partagés entre personnages »).
- Journal continu (`DailyLogJournalDB.journal`) sur toute la vie du personnage, une entrée par temps fort, rattachée à sa session :
  - montée de niveau (`PLAYER_LEVEL_UP`) ;
  - quête rendue (`QUEST_TURNED_IN`), avec titre, XP et or de la récompense ;
  - butin remarquable (`CHAT_MSG_LOOT`), qualité rare (bleu) ou mieux par défaut ;
  - zone visitée pour la première fois (`ZONE_CHANGED_NEW_AREA`) et découverte de la carte (« Découverte : … », `UI_INFO_MESSAGE`) ;
  - mort (`PLAYER_DEAD`), avec le lieu.
- Or : gains et pertes cumulés par session (`PLAYER_MONEY`), avec le détail par source, sans entrée au journal (voir « Suivi de l'or »).
- Écriture hors combat : un temps fort reçu en combat est mis en attente et écrit à la sortie du combat.
- Résumé des temps forts d'une session, construit à partir du journal ; rappel de la session précédente à la connexion.
- Commande `/journal` :
  - `/journal` : session en cours
  - `/journal sessions [n]` : n dernières sessions
  - `/journal resume [n]` : temps forts de la session n (en cours par défaut)
  - `/journal log [n]` : n dernières entrées du journal
  - `/journal help` : aide

## Suivi de l'or (v0.6.0)

- Chaque session garde l'or **gagné**, l'or **perdu** et le **solde net**, plus la bourse au début et à la fin.
- **Détail par source**, deviné d'après la fenêtre ouverte au moment du mouvement : quêtes, butin, marchand (ventes, achats et réparations), hôtel des ventes, courrier, échanges, entraîneurs, vols, banque de guilde, barbier, sinon « autre ».
- **Session précédente** :
  - en tête de l'onglet Session (session en cours) : bloc « Or de la session précédente » avec gagné, perdu, net, bourse début → fin et détail par source ;
  - dans le rappel au login (chat) : ligne « Or : +X gagnés, -Y perdus, net ±Z » et ligne « dont » par source ;
  - dans le sous-titre des onglets Todo/Notes ouverts au login : « Laissé à la session du … (or : ±Z) ».
- **Sessions plus anciennes** : avec `<` `>` dans l'onglet Session, chaque session affiche son bloc « Or de cette session » ; `/journal or [n]` donne dans le chat le bilan des n dernières sessions (10 par défaut) et le total de la période.
- Données : `session.moneyGained`, `session.moneySpent` (cuivre, déjà présents depuis la v0.2.0) et `session.moneyBySource[source] = { gained, spent }` (nouveau : les sessions jouées avant la v0.6.0 ont leurs totaux mais pas le détail).

## Skin « journal » (v0.6.0)

- Nouvelle apparence par défaut, dans l'esprit d'un vieux carnet de bord : page de **parchemin**, **cadre de bois**, titre « Journal de bord » en police de livre (Morpheus, celle des titres de quêtes) avec un filet ornemental, texte à l'**encre brune**, titres de rubriques en rouge sombre, gains en vert et pertes en rouge foncé lisibles sur le papier.
- **Onglets stylisés** : bandes de cuir clair, l'onglet choisi plus foncé et souligné, libellés en police de livre.
- **Encart des todos** sur parchemin, bordure brune.
- Uniquement des polices et textures du client WoW (aucune image ajoutée, aucune bibliothèque externe, rien de repris d'un autre addon).
- Réglage : bouton « Apparence du journal » dans l'onglet Réglages (Journal ↔ Classique), ou `/journal skin [journal|classique]`. Le changement est immédiat, sans `/reload`. Le skin classique est l'apparence des versions 0.4 et 0.5.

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
- Encart et onglet Todo utilisent les mêmes données (`DailyLogJournalSharedDB.todos`, todos visibles sur ce personnage) : un ajout, une coche ou une suppression, d'un côté ou par commande, met l'autre à jour aussitôt.
- Titre de l'encart : clic gauche replie/déplie, clic droit ouvre l'onglet Todo, glisser déplace l'encart. La position est sauvegardée par personnage (`settings.trackerPoint`), l'état replié aussi (`settings.trackerCollapsed`).
- Position par défaut : en haut à droite, sous la minimap.
- Réglages : case « Encart des todos à l'écran » dans l'onglet Réglages, ou `/journal encart` (afficher/masquer) ; `/journal encart reset` remet l'encart à sa place par défaut.

## Notes et todos partagés entre personnages (v0.7.0)

- **Par défaut, une note ou un todo est partagé** : il s'affiche sur tous les personnages du compte qui ont l'addon activé (y compris ceux créés plus tard).
- **Bouton « Persos » sur chaque ligne** des onglets Todo et Notes (libellé « Tous », « Moi », un nom ou « N persos ») : il ouvre un petit cadre « Visible pour : » avec une case « Tous les personnages » et une case par personnage connu du compte (couleur de classe, « (vous) » pour le personnage connecté). Chaque clic s'applique tout de suite. Une ligne n'apparaît que sur les personnages cochés (onglets, encart, rappel au login, compteurs).
  - Décocher un personnage quand « Tous » est coché garde tous les autres ; recocher tous les personnages connus redonne « Tous ».
  - Le dernier personnage coché ne peut pas être décoché (la ligne ne serait plus visible nulle part).
  - Survoler le bouton : à qui la ligne est visible, qui l'a écrite et quand, qui a coché le todo.
- **Case « Voir aussi ceux des autres persos »** en bas des onglets : affiche en grisé les lignes réservées à d'autres personnages, pour les réaffecter depuis n'importe quel personnage.
- **État partagé** : cocher un todo sur un personnage le coche pour tous ceux qui le voient. Supprimer une ligne la supprime pour tous ; « Retirer les terminés » ne retire que les todos terminés visibles sur le personnage connecté.
- Liste des personnages : un personnage s'inscrit à sa première connexion avec l'addon. `/journal persos` les liste, `/journal persos oublier <Nom>` en retire un (personnage supprimé, par exemple).
- Commande : `/journal cible note|todo <n> tous|moi|Nom1,Nom2` (numéro de `/journal notes liste`).
- Synchronisation : le jeu lit les sauvegardes du compte à la connexion et les écrit à la déconnexion (ou au `/reload`). Un changement fait sur un personnage apparaît sur un autre à sa prochaine connexion.
- **Migration depuis la v0.6.0** : les notes et todos existants de chaque personnage passent dans la base du compte à sa première connexion en v0.7.0, sans perte (texte, dates, sessions, état coché), **réservés à ce personnage** (rien ne change à l'écran). Le bouton « Persos » permet ensuite de les partager.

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
- Suivi de l'or (v0.6.0), hypothèses :
  - la source d'un mouvement est **devinée** : fenêtre ouverte (événements `MERCHANT_SHOW`, `MAIL_SHOW`, `AUCTION_HOUSE_SHOW`, `TRADE_SHOW`, `TRAINER_SHOW`, `TAXIMAP_OPENED`, `GUILDBANKFRAME_OPENED`, `BARBER_SHOP_OPEN`, `LOOT_OPENED` et leurs fermetures, ou `PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE`), ou événement de moins de 2 s (quête rendue, `CHAT_MSG_MONEY` pour l'argent ramassé). Une quête ou un butin ne peuvent que rapporter ; tout le reste tombe dans « autre » ;
  - un événement absent du client est ignoré sans erreur (inscription protégée) ;
  - la bourse lue à chaque entrée dans le monde (`PLAYER_ENTERING_WORLD`) sert de référence : un mouvement pendant un écran de chargement n'est pas compté ;
  - l'or des sessions jouées avant la v0.6.0 n'a pas de détail par source.
- Partage entre personnages (v0.7.0), à valider en jeu :
  - le personnage est identifié par « Nom-Royaume » (`UnitName`, `GetNormalizedRealmName`) lu à `PLAYER_LOGIN` ; renommer un personnage le fait apparaître comme un nouveau personnage (l'ancien nom s'oublie avec `/journal persos oublier`) ;
  - les sauvegardes `SavedVariables` du compte sont communes à tous les royaumes d'un même compte WoW ;
  - couleurs de classe : `RAID_CLASS_COLORS[classe].colorStr` ; sinon les noms s'affichent sans couleur.
- Skin journal (v0.6.0), à valider en jeu (c'est la partie la plus incertaine, une capture d'écran m'aidera) :
  - parchemin : atlas `QuestBG-Parchment` s'il existe (vérifié par `C_Texture.GetAtlasInfo`), sinon le fichier `Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal` ; une couleur parchemin unie est toujours dessous, donc la page reste lisible même si aucune texture n'est trouvée ;
  - cadre : `Interface\AchievementFrame\UI-Achievement-WoodBorder` (bordure de bois des hauts faits) ; s'il manque, la fenêtre n'a pas de cadre mais reste utilisable ;
  - filet sous le titre : `Interface\QuestFrame\UI-HorizontalBreak` ;
  - polices : `Fonts\MORPHEUS.TTF` pour les titres et onglets (remplacée par la police standard en russe, coréen et chinois), police standard du jeu pour le texte, sans ombre. Le client n'a pas de vraie police manuscrite : Morpheus est la plus proche d'un livre ;
  - les textures du modèle `BasicFrameTemplateWithInset` sont masquées en skin journal ; le bouton de fermeture (croix rouge), les barres de défilement et les champs de saisie gardent leur aspect standard ;
  - les liens d'objets gardent leur couleur de qualité (le bleu et le violet restent lisibles sur le parchemin, le vert un peu moins).
- Encart des todos (v0.5.0), à valider en jeu :
  - le modèle `BackdropTemplate` (fond sombre semi-transparent et bordure d'infobulle) existe dans le client Forever ; sinon l'encart s'affiche sans fond ;
  - position par défaut choisie à l'aveugle (en haut à droite, 90 px du bord, 260 px sous le haut de l'écran) : elle peut chevaucher le suivi des quêtes de Blizzard ou un autre addon ; il suffit de glisser le titre ;
  - l'encart reste visible en combat et cliquable (aucune action protégée) : dites-moi si vous préférez qu'il se cache en combat ;
  - la position est gardée dans la base de l'addon (`SetDontSavePosition`), pas dans le cache d'interface du jeu.

## Tests hors jeu

- `lua5.1 tests/simulation.lua` rejoue une session avec une API WoW factice (journal, résumé, or par source, session précédente, `/journal or`).
- `lua5.1 tests/shared_simulation.lua` simule plusieurs personnages du même compte (rechargement de l'addon à chaque connexion) : migration v0.6.0, partage par défaut, sélecteur de personnages, état coché partagé, encart, `/journal cible`, `/journal persos`.
- `lua5.1 tests/notes_simulation.lua` teste les notes, la todo list et l'interface (onglets, bouton de minimap : clics, glisser, réglage) l'encart des todos (coche depuis l'encart, synchronisation avec l'onglet, repli, glisser, réglage), le bilan d'or dans l'interface et le changement de skin, avec des cadres factices : la logique est vérifiée, pas le rendu à l'écran.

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

### 5 quater. Tester l'or et le skin journal (nouveau en v0.6.0)

1. Ouvrir la fenêtre (`/journal ui`) : elle doit ressembler à une **page de parchemin** avec un cadre de bois, le titre « Journal de bord » et des onglets en cuir. Faire une capture d'écran et me l'envoyer : c'est le point le plus incertain.
2. Onglet Réglages, bouton « Apparence du journal » : passer en « Classique » puis revenir à « Journal (parchemin) ». Le changement doit être immédiat. L'encart des todos change aussi.
3. Vendre un objet gris chez un marchand, réparer, ouvrir un courrier avec de l'or, rendre une quête : l'onglet Session (session en cours) doit afficher « Or de la session en cours » avec ces mouvements rangés par source (marchand, courrier, quêtes).
4. Se déconnecter et revenir : le chat affiche « Or : +X gagnés, -Y perdus, net ±Z » dans le rappel, et l'onglet Session commence par « Or de la session précédente ».
5. `/journal or` : bilan des dernières sessions. À me signaler : un mouvement rangé dans la mauvaise source, ou trop de « autre ».

### 6. Tester le rappel au login suivant

1. Laisser au moins un todo **non coché**.
2. Faire `/reload` : la fenêtre ne doit **pas** s'ouvrir toute seule (un /reload ne compte pas comme une nouvelle session) et `/journal` doit montrer la même session.
3. Revenir à l'écran des personnages (Menu, **Déconnexion**, ou `/logout`), puis rentrer avec **le même personnage**.
4. Attendu : la fenêtre de notes s'ouvre toute seule avec la date de la session précédente, et le chat affiche le résumé de la session précédente.
5. `/journal sessions` doit maintenant lister 2 sessions.

Le journal et les sessions sont propres à chaque personnage : un autre personnage aura un journal vide. Les notes et todos, eux, sont partagés (voir 6 bis).

### 6 bis. Tester le partage entre personnages (nouveau en v0.7.0)

1. Sur un premier personnage (A) : si vous aviez des notes en v0.6.0, un message du chat indique qu'elles ont été déplacées dans le journal du compte ; elles s'affichent comme avant avec le bouton « Moi ».
2. Toujours sur A : `/journal note Note pour tout le compte` et `/journal todo Todo partagé`. Leur bouton affiche « Tous ».
3. Se déconnecter et entrer avec un second personnage (B) : la fenêtre s'ouvre avec le todo partagé ; la note partagée est dans l'onglet Notes ; les anciennes notes de A n'y sont pas.
4. Sur B : **cocher « Todo partagé »**. Dans l'onglet Notes, cliquer le bouton « Tous » de la note, puis décocher A dans le cadre « Visible pour » : le bouton devient « Moi ».
5. Revenir sur A : le todo est **coché** ; la note réservée à B n'apparaît plus. Cocher « Voir aussi ceux des autres persos » : elle réapparaît en grisé, et on peut la réaffecter.
6. Le personnage B doit apparaître dans `/journal persos`.

### 7. Si quelque chose ne va pas : quoi me renvoyer

- **Une fenêtre d'erreur Lua** : une capture d'écran de la fenêtre entière suffit. Le texte est encore mieux : le message commence par le nom d'un fichier (par exemple `DailyLogJournal/Notes.lua:42: ...`), le recopier tel quel avec les lignes en dessous.
- **Rien ne se passe** : dire quelle commande a été tapée, ce qui s'est affiché (ou non), et si l'addon apparaît bien coché dans la liste AddOns.
- **Optionnel, si on me le demande** : le fichier de sauvegarde `_forever_\WTF\Account\<COMPTE>\<Royaume>\<Personnage>\SavedVariables\DailyLogJournal.lua` (journal du personnage) et `_forever_\WTF\Account\<COMPTE>\SavedVariables\DailyLogJournal.lua` (notes et todos du compte). Ils ne sont écrits qu'à la déconnexion ou au /reload.
