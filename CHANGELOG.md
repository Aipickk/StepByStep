# Changelog

## 1.4.2

- Fix: some texts of the window still stayed empty the first time it opened after launching the game. The window now switches its texts to the game's font for an instant and back to its own font, which makes the game draw them (tested in game).

## 1.4.1

- Fix: the first time you opened the window after logging in, some of its texts could stay empty until a /reload. The window's fonts now load as soon as you log in, and its texts are written again once the fonts are ready.

## 1.4.0

- New: today's walk drawn on the minimap, as a brass line around you. It follows the zoom, indoors and outdoors, the rotating minimap and square minimaps, and joins the stretches walked on every map of the continent. New setting "Draw today's walk on the minimap" and new command /steps trail minimap.
- New: heat map of the places you walk the most, every day together. The flame button of the panel at the bottom left of the world map (or /steps heat) switches between the walk of the day and the heat map; the more you walked somewhere, the brighter it glows. The walks of the last 7 days are added to it the first time. /steps heat clear erases it.
- New: six Explorer badges for the number of zones you walked through (5, 10, 20, 30, 40 and 50 zones, 200 steps in each). The History tab shows how many zones you have explored, and /steps zones writes it in the chat.

## 1.3.0

- New: today's walk drawn on the world map. When you open the map, a brass line shows the path you walked or ran in the zone shown, from a green dot (where you started) to a brass dot (where you stopped). Cities and zones also show on the map of the zone or continent around them.
- A small Step by Step panel at the bottom left of the map gives the distance walked on that map; its arrows show the walks of the last 7 days.
- Your position is saved only when you walk or run (and run back as a ghost), and only after you have really moved; straight lines keep only their two ends, so the saved file stays light. Mounts, flight paths, vehicles, flying forms and swimming cut the line, and nothing is saved in dungeons.
- New setting "Draw my walk on the world map", and new commands: /steps trail (show or hide), /steps trail clear (erase everything), /steps trail clear today (erase today only).

## 1.2.2

- The window now sits above the game's unit frames and other buttons, which no longer show through it.

## 1.2.1

- Fix: in the ranking, your own character no longer appears twice when WoW Forever sends your messages back under your full name ("Aipickk" and "Aipickk Hunting").
- Today page: distance as a ghost has its own colour and its own name under the bar (it was counted with vehicles), and the names under the bar are shorter so they all fit.
- "Steps today" starts with a capital letter, and the "All time" button text fits in its button in French ("Au total").
- Zone names no longer show the English name in brackets.
- French: numbers and their % sign stay on the same line.

## 1.2.0

- New layout: today's steps sit in the middle of a round dial that lights up towards your daily goal, with your distance on foot, jumps and goal streak underneath, and the zone you are in.
- Below it, today's travel log: every figure on its own dotted line, a bar showing how you moved (run, walk, swim, mount, flight paths), and the zones where you walked the most. The page scrolls.
- The four tabs are now an icon bar along the bottom of the window, which is a little taller.

## 1.1.0

- New look, "Compass": night-blue map with a brass border and rivets, so the window can be recognised at a glance.
- New fonts: Cinzel for titles and Inter for text (SIL Open Font License, in Media\Fonts). If the game can't load them, it keeps its own font.

## 1.0.2

- Character names with a space (WoW Forever allows them) now work in the tooltip and the ranking. 1.0.1 left them out.
- Works when the game gives no realm name: players are then known by their name alone.

## 1.0.1

- Fixed a Lua error (Comm.lua:79) when another player's addon passed on a broken player name. Broken messages from other players are now dropped quietly, and broken names saved by 1.0.0 are removed.

## 1.0.0

- First release for WoW Forever (interface 16001).
- Step counter worked out from your speed: walking, running and ghost runs make steps; swimming, mounts, flight paths, vehicles and flying forms count as distance. Jumps are counted too.
- Step length by race and sex, measured on in-game videos (walking and running).
- Pocket counter with today's steps and the daily goal, movable and lockable.
- Daily goal with a banner, a chat line, a sound and a streak of days in a row.
- Window with four tabs: Today, History (14-day chart, records, all characters, top zones), 26 Badges and Ranking.
- Steps in the tooltip: hover a player who has the addon to see their total and today's steps.
- Ranking: World (every player the addon knows, passed on from realm to realm) and Battle.net friends, by all-time or today's steps. Sharing can be turned off.
- Metric or imperial units, minimap button and settings page (Options > AddOns).
- English and French.

---

# Journal des modifications

## 1.2.2

- La fenêtre passe au-dessus des cadres de personnage du jeu et des autres boutons, qui ne s'affichent plus par-dessus.

## 1.2.1

- Correction : dans le classement, ton personnage n'apparaît plus deux fois quand WoW Forever renvoie tes messages sous ton nom complet (« Aipickk » et « Aipickk Hunting »).
- Page Aujourd'hui : la distance en fantôme a sa propre couleur et son propre nom sous la barre (elle était comptée avec les véhicules), et les noms sous la barre sont plus courts pour tenir en entier.
- « Pas aujourd'hui » prend une majuscule, et le bouton « Depuis le début » devient « Au total » pour tenir dans son cadre.
- Les noms de zone n'affichent plus le nom anglais entre parenthèses.
- Les nombres et leur signe % restent sur la même ligne.

## 1.2.0

- Nouvelle mise en forme : les pas du jour sont au centre d'un cadran rond qui s'allume jusqu'à ton objectif du jour, avec en dessous ta distance à pied, tes sauts et ta série d'objectifs, puis la zone où tu es.
- En dessous, le carnet de route du jour : chaque chiffre sur sa ligne à pointillés, une barre qui montre comment tu t'es déplacé (course, marche, nage, monture, trajets aériens) et les zones où tu as le plus marché. La page défile.
- Les quatre onglets forment maintenant une barre d'icônes en bas de la fenêtre, qui est un peu plus haute.

## 1.1.0

- Nouvelle apparence, « Boussole » : carte bleu nuit avec une bordure en laiton et des rivets, pour reconnaître la fenêtre au premier coup d'œil.
- Nouvelles polices : Cinzel pour les titres et Inter pour le texte (licence SIL Open Font License, dans Media\Fonts). Si le jeu ne peut pas les charger, il garde sa propre police.

## 1.0.2

- Les noms de personnage avec un espace (WoW Forever les autorise) marchent maintenant dans l'infobulle et le classement. La 1.0.1 les laissait de côté.
- Fonctionne quand le jeu ne donne pas de nom de royaume : les joueurs sont alors reconnus par leur nom seul.

## 1.0.1

- Correction d'une erreur Lua (Comm.lua:79) quand l'addon d'un autre joueur faisait suivre un nom de joueur mal formé. Les messages cassés venant d'autres joueurs sont maintenant ignorés sans bruit, et les noms cassés enregistrés par la 1.0.0 sont supprimés.

## 1.0.0

- Première version pour WoW Forever (interface 16001).
- Compteur de pas calculé à partir de ta vitesse : la marche, la course et les retours en fantôme font des pas ; la nage, les montures, les trajets aériens, les véhicules et les formes de vol comptent comme distance. Les sauts sont comptés aussi.
- Longueur du pas selon la race et le sexe, mesurée sur des vidéos en jeu (marche et course).
- Compteur de poche avec les pas du jour et l'objectif, déplaçable et verrouillable.
- Objectif du jour avec une bannière, une ligne dans la discussion, un son et une série de jours de suite.
- Fenêtre à quatre onglets : Aujourd'hui, Historique (graphique de 14 jours, records, tous les personnages, zones préférées), 26 Badges et Classement.
- Pas dans l'infobulle : survole un joueur qui a l'addon pour voir son total et ses pas du jour.
- Classement : Monde (tous les joueurs que l'addon connaît, transmis de royaume en royaume) et Amis Battle.net, en pas depuis le début ou du jour. Le partage peut être coupé.
- Unités métriques ou impériales, bouton de la minicarte et page de réglages (Options > AddOns).
- Français et anglais.
