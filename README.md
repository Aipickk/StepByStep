# Step by Step

**For World of Warcraft: Forever.** Step by Step counts your character's steps across Azeroth, with a daily goal, a 14-day history, badges for real-world distances, a ranking, your steps in your tooltip, your walk drawn on the world map and the minimap, and a heat map of the places you walk the most. Useless, so absolutely essential.

## Features

- **Pocket counter**: a small bar with today's steps and your daily goal. Hover it for today, this session and your character's total. Drag it anywhere, or lock it.
- **Daily goal** (10,000 steps by default, from 1,000 to 50,000 in the settings): a progress bar, a banner, a chat line and a sound when you reach it, and your streak of days in a row.
- **Today tab**: steps, distance and time on foot, walking and running, ghost runs, jumps, and the distance swum, ridden, flown on flight paths or covered in vehicles and flying forms. Plus this session's numbers.
- **History tab**: a chart of your last 14 days with the goal line, your best day, the 7-day average, the days with the goal reached, your character's totals, all your characters together, and the zones where you walked the most.
- **Badges tab**: 32 badges, from First Steps to Around the Equator, through the 5K, the half marathon, the marathon, crossing the English Channel by swimming, ghost runs, jumps, streaks, and the Explorer badges for the number of zones you walked through (5, 10, 20, 30, 40 and 50 zones). Each one shows your progress.
- **Steps in the tooltip**: hover a player who has the addon to see their total steps and today's steps, as with Curator. Your own tooltip shows yours.
- **Ranking tab**: your place among every player the addon knows (World) or among your Battle.net friends who use it, by all-time steps or today's steps.
- **Walk on the world map**: open the map to see the path you walked or ran today in the zone shown, as a brass line from a green dot (start) to a brass dot (last point). A small panel at the bottom left gives the distance walked on that map, and its arrows show the last 7 days.
- **Heat map**: the flame button of that panel switches the world map to the places you walk the most, every day together. The more you walked somewhere, the brighter it glows, from night blue to green, brass and light.
- **Walk on the minimap**: today's walk is also drawn around you on the minimap, as a brass line. It follows the zoom, indoors and outdoors, the rotating minimap and square minimaps.
- Metric (meters, kilometers) or imperial (yards, miles) units.
- English and French.

## How steps are counted

The game has no step data. Step by Step reads your character's speed four times a second and adds up the distance. The step length depends on your race and sex: it was measured on in-game videos, by counting the steps per second at the normal walking and running speeds (for example, a male orc makes about 1.9 steps per second when walking and 3 when running, so a walking step of about 1.2 m and a running step of about 2.1 m). Races not measured yet use the average of the measured ones. Speed bonuses (Tauren racial, Aspect of the Cheetah, Sprint, run speed enchants…) are taken into account on their own: the game plays the walking and running animations faster when you move faster, and the addon reads your real speed, so the steps go up with the bonus. Only movement on foot makes steps (walking, running, and running back as a ghost); swimming, mounts, flight paths, vehicles and flying forms are counted as distance. Movement in the air (jumps, falls) and teleports are left out. Steps are counted per character, and the history keeps 60 days.

## Walk on the world map

- Your position is read twice a second while you walk or run (and when you run back as a ghost). A point is saved only after you have moved about 7 meters, and points that carry on in a straight line replace each other, so a long road keeps only its two ends. A day of walking takes a few kilobytes in the saved file.
- Mounts, flight paths, vehicles, flying forms and swimming cut the line; teleports and hearthstones start a new line. Nothing is saved where the game gives no position (dungeons and raids).
- Each walk is saved with the map it was made on. City walks (Orgrimmar, Stormwind…) also show on the map of the zone around them, and zone walks on the continent map.
- The walks of the last 7 days are kept. Turn the drawing off with "Draw my walk on the world map" in the settings or `/steps trail` (the walk is still saved), and erase it with `/steps trail clear` (everything) or `/steps trail clear today`.
- The minimap shows today's walk only, with the stretches walked on every map of the continent you are on. Turn it off with "Draw today's walk on the minimap" in the settings or `/steps trail minimap`.

## Heat map

- Each zone map is cut into a grid of 100 x 100 squares (about 30 meters each). Every time a point of your walk is saved, the distance walked is added to the squares it crosses. Nothing is ever thrown away, so the heat map grows with every walk.
- When you first start 1.4.0, the walks of the last 7 days already saved are added to it, so it is not empty.
- Click the flame button of the panel at the bottom left of the world map, or type `/steps heat`, to switch between the walk of the day and the heat map. `/steps heat clear` erases it.

## Explorer badges

- A zone counts as explored once you have taken 200 steps on foot there. A cave, a building or a dungeon counts for the zone it is in.
- Six badges: Curious Traveler (5 zones), Pathfinder (10), Explorer (20), Seasoned Explorer (30), Cartographer (40) and World Walker (50). The Badges tab shows how many zones you have explored, and the History tab shows the count next to the zones where you walked the most. `/steps zones` writes it in the chat.

## Ranking and tooltip

Addons can't reach the Internet, so there is no website behind the ranking: the addons talk to each other inside the game, through hidden addon messages.

- **Tooltip**: when you hover a player, the addon asks their addon for their numbers by an invisible whisper, and adds a line to the tooltip as soon as the answer comes in. Only players on your realm or connected realms, or in your group, can be asked, and the answer is kept so the line shows straight away next time.
- **World**: every player the addon has heard of: players met through tooltips, your group, your guild, a hidden channel shared by the addon users of your realm, your Battle.net friends, and the leaders all these addons pass on to each other. That way the best walkers move from realm to realm through friends and groups. It is the closest thing to a world ranking an addon can do, but it only knows the players its network has reached.
- **Battle.net friends**: your friends who use the addon, whatever their realm. Only BattleTags are shown, never real names.
- Numbers nobody can reach (more steps than a whole day of running allows) are thrown away. A player who hasn't been heard of for 30 days leaves the ranking.
- Don't want to share? Turn off "Share my steps with other players" in the settings, or type `/steps share`. You can also hide the tooltip line.

## Commands

- `/steps` or `/pas`: show or hide the window
- `/steps today`: today's steps in the chat
- `/steps counter`: show or hide the pocket counter
- `/steps lock`: lock or unlock the pocket counter
- `/steps goal 10000`: set the daily goal
- `/steps miles`: switch between meters and kilometers, and yards and miles
- `/steps reset`: move the window and the counter back to their default places
- `/steps minimap`: show or hide the minimap button
- `/steps ranking`: open the ranking
- `/steps share`: share your steps with other players or not
- `/steps trail`: show or hide your walk on the world map
- `/steps trail clear`: erase every walk drawn on the map (`/steps trail clear today`: today's only)
- `/steps trail minimap`: show or hide today's walk on the minimap
- `/steps heat`: switch the world map between the walk of the day and the heat map (`/steps heat clear`: erase the heat map)
- `/steps zones`: zones explored on foot
- `/steps help`: list the commands

## Minimap button and settings

- A button sits around the minimap: left click opens or closes the window, right click opens the settings, and you can drag it around the minimap.
- Step by Step has its own page in the game menu: Options > AddOns > Step by Step, with the pocket counter, the banner, the chat line, the sound, the units, sharing, the tooltip line, the walk on the world map and the daily goal.

## Fonts

The window uses Cinzel and Inter, under the SIL Open Font License (license files in Media/Fonts).

---

# Pas à pas

**Pour World of Warcraft: Forever.** Pas à pas compte les pas de ton personnage dans tout Azeroth, avec un objectif du jour, un historique de 14 jours, des badges pour des distances du monde réel, un classement, tes pas dans ton infobulle, ta marche tracée sur la carte du monde et la minicarte, et une carte de chaleur des endroits où tu marches le plus. Inutile, donc indispensable.

## Fonctions

- **Compteur de poche** : une petite barre avec tes pas du jour et ton objectif. Survole-la pour voir le jour, la session et le total de ton personnage. Fais-la glisser où tu veux, ou verrouille-la.
- **Objectif du jour** (10 000 pas par défaut, de 1 000 à 50 000 dans les réglages) : une barre de progression, une bannière, une ligne dans la discussion et un son quand tu l'atteins, et ta série de jours de suite.
- **Onglet Aujourd'hui** : pas, distance et temps à pied, marche et course, courses en fantôme, sauts, et la distance à la nage, sur une monture, en trajet aérien ou en véhicule et forme de vol. Plus les chiffres de la session.
- **Onglet Historique** : un graphique de tes 14 derniers jours avec la ligne de l'objectif, ton meilleur jour, la moyenne sur 7 jours, les jours où l'objectif est atteint, les totaux de ton personnage, tous tes personnages ensemble, et les zones où tu as le plus marché.
- **Onglet Badges** : 32 badges, des Premiers pas au Tour de l'équateur, en passant par le 5 km, le semi-marathon, le marathon, la traversée de la Manche à la nage, les courses en fantôme, les sauts, les séries, et les badges Explorateur pour le nombre de zones parcourues (5, 10, 20, 30, 40 et 50 zones). Chacun montre ta progression.
- **Pas dans l'infobulle** : survole un joueur qui a l'addon pour voir son total de pas et ses pas du jour, comme avec Curator. Ta propre infobulle montre les tiens.
- **Onglet Classement** : ta place parmi tous les joueurs que l'addon connaît (Monde) ou parmi tes amis Battle.net qui l'utilisent, en pas depuis le début ou en pas du jour.
- **Marche sur la carte du monde** : ouvre la carte pour voir le chemin que tu as parcouru en marchant ou en courant aujourd'hui dans la zone affichée, sous forme d'une ligne dorée, d'un point vert (départ) à un point doré (dernier point). Un petit panneau en bas à gauche donne la distance parcourue sur cette carte, et ses flèches montrent les 7 derniers jours.
- **Carte de chaleur** : le bouton flamme de ce panneau fait passer la carte du monde aux endroits où tu marches le plus, tous jours confondus. Plus tu as marché quelque part, plus ça brille, du bleu nuit au vert, au doré puis à la lumière.
- **Marche sur la minicarte** : ta marche du jour est aussi tracée autour de toi sur la minicarte, en ligne dorée. Elle suit le zoom, l'intérieur et l'extérieur, la minicarte qui tourne et les minicartes carrées.
- Unités métriques (mètres, kilomètres) ou impériales (yards, miles).
- Français et anglais.

## Comment les pas sont comptés

Le jeu ne connaît pas les pas. Pas à pas lit la vitesse de ton personnage quatre fois par seconde et additionne la distance. La longueur du pas dépend de ta race et de ton sexe : elle a été mesurée sur des vidéos en jeu, en comptant les pas par seconde aux vitesses normales de marche et de course (par exemple, un orc fait environ 1,9 pas par seconde en marchant et 3 en courant, soit un pas de marche d'environ 1,2 m et un pas de course d'environ 2,1 m). Les races pas encore mesurées utilisent la moyenne des races mesurées. Les bonus de vitesse (racial des Taurens, Aspect du guépard, Sprint, enchantements de vitesse…) sont pris en compte tout seuls : le jeu accélère les animations de marche et de course quand tu vas plus vite, et l'addon lit ta vraie vitesse, donc le nombre de pas augmente avec le bonus. Seuls les déplacements à pied font des pas (marche, course et retour en fantôme) ; la nage, les montures, les trajets aériens, les véhicules et les formes de vol comptent comme distance. Les mouvements en l'air (sauts, chutes) et les téléportations ne comptent pas. Les pas sont comptés par personnage, et l'historique garde 60 jours.

## Marche sur la carte du monde

- Ta position est lue deux fois par seconde quand tu marches ou que tu cours (et quand tu reviens en fantôme). Un point n'est enregistré qu'après environ 7 mètres de déplacement, et les points qui continuent en ligne droite se remplacent, donc une longue route ne garde que ses deux bouts. Une journée de marche prend quelques kilo-octets dans le fichier de sauvegarde.
- Les montures, les trajets aériens, les véhicules, les formes de vol et la nage coupent la ligne ; les téléportations et les pierres de foyer commencent une nouvelle ligne. Rien n'est enregistré là où le jeu ne donne pas la position (donjons et raids).
- Chaque marche est enregistrée avec la carte où elle a été faite. Les marches en ville (Orgrimmar, Hurlevent…) s'affichent aussi sur la carte de la zone autour, et celles d'une zone sur la carte du continent.
- Les marches des 7 derniers jours sont gardées. Cache le tracé avec « Tracer ma marche sur la carte du monde » dans les réglages ou `/pas tracé` (la marche reste enregistrée), et efface-le avec `/pas tracé effacer` (tout) ou `/pas tracé effacer jour`.
- La minicarte montre seulement la marche du jour, avec les morceaux parcourus sur toutes les cartes du continent où tu es. Cache-la avec « Tracer ma marche du jour sur la minicarte » dans les réglages ou `/pas tracé minicarte`.

## Carte de chaleur

- Chaque carte de zone est découpée en une grille de 100 x 100 cases (environ 30 mètres chacune). Chaque fois qu'un point de ta marche est enregistré, la distance parcourue s'ajoute aux cases traversées. Rien n'est jamais effacé tout seul, donc la carte de chaleur grandit à chaque marche.
- Au premier lancement de la 1.4.0, les marches des 7 derniers jours déjà enregistrées y sont ajoutées, pour qu'elle ne soit pas vide.
- Clique sur le bouton flamme du panneau en bas à gauche de la carte du monde, ou tape `/pas chaleur`, pour passer de la marche du jour à la carte de chaleur. `/pas chaleur effacer` l'efface.

## Badges Explorateur

- Une zone compte comme explorée dès que tu y as fait 200 pas à pied. Une grotte, un bâtiment ou un donjon compte pour la zone où il se trouve.
- Six badges : Voyageur curieux (5 zones), Éclaireur (10), Explorateur (20), Explorateur chevronné (30), Cartographe (40) et Arpenteur du monde (50). L'onglet Badges montre combien de zones tu as explorées, et l'onglet Historique affiche le nombre à côté des zones où tu as le plus marché. `/pas zones` l'écrit dans la discussion.

## Classement et infobulle

Un addon n'a pas accès à Internet, donc il n'y a pas de site derrière le classement : les addons se parlent entre eux dans le jeu, par des messages d'addon invisibles.

- **Infobulle** : quand tu survoles un joueur, l'addon demande ses chiffres à son addon par un chuchotement invisible, et ajoute une ligne à l'infobulle dès que la réponse arrive. Seuls les joueurs de ton royaume ou des royaumes connectés, ou de ton groupe, peuvent être interrogés, et la réponse est gardée pour que la ligne s'affiche tout de suite la fois suivante.
- **Monde** : tous les joueurs dont l'addon a eu des nouvelles : les joueurs croisés via l'infobulle, ton groupe, ta guilde, un canal caché partagé par les utilisateurs de l'addon de ton royaume, tes amis Battle.net, et les meilleurs que tous ces addons se font suivre. Comme ça, les meilleurs marcheurs passent de royaume en royaume grâce aux amis et aux groupes. C'est ce qui se rapproche le plus d'un classement mondial pour un addon, mais il ne connaît que les joueurs que son réseau a atteints.
- **Amis Battle.net** : tes amis qui utilisent l'addon, quel que soit leur royaume. Seuls les BattleTags s'affichent, jamais les vrais noms.
- Les chiffres impossibles (plus de pas qu'une journée entière de course n'en permet) sont jetés. Un joueur sans nouvelles depuis 30 jours quitte le classement.
- Tu ne veux pas partager ? Décoche « Partager mes pas avec les autres joueurs » dans les réglages, ou tape `/pas partage`. Tu peux aussi cacher la ligne de l'infobulle.

## Commandes

- `/pas` ou `/steps` : afficher ou cacher la fenêtre
- `/pas jour` : tes pas du jour dans la discussion
- `/pas compteur` : afficher ou cacher le compteur de poche
- `/pas verrou` : verrouiller ou déverrouiller le compteur de poche
- `/pas objectif 10000` : régler l'objectif du jour
- `/pas miles` : passer des mètres et kilomètres aux yards et miles, et inversement
- `/pas reset` : remettre la fenêtre et le compteur à leur place de départ
- `/pas minicarte` : afficher ou cacher le bouton de la minicarte
- `/pas classement` : ouvrir le classement
- `/pas partage` : partager tes pas avec les autres joueurs ou non
- `/pas tracé` : afficher ou cacher ta marche sur la carte du monde
- `/pas tracé effacer` : effacer toutes les marches tracées sur la carte (`/pas tracé effacer jour` : seulement celle du jour)
- `/pas tracé minicarte` : afficher ou cacher la marche du jour sur la minicarte
- `/pas chaleur` : passer la carte du monde de la marche du jour à la carte de chaleur (`/pas chaleur effacer` : effacer la carte de chaleur)
- `/pas zones` : zones explorées à pied
- `/pas aide` : liste des commandes

## Bouton de la minicarte et réglages

- Un bouton se trouve autour de la minicarte : clic gauche pour ouvrir ou fermer la fenêtre, clic droit pour les réglages, et tu peux le faire glisser autour de la minicarte.
- Pas à pas a sa propre page dans le menu du jeu : Options > AddOns > Pas à pas, avec le compteur de poche, la bannière, la ligne dans la discussion, le son, les unités, le partage, la ligne de l'infobulle, la marche sur la carte du monde et l'objectif du jour.

## Polices

La fenêtre utilise Cinzel et Inter, sous licence SIL Open Font License (fichiers de licence dans Media/Fonts).
