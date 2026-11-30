# Changelog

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
