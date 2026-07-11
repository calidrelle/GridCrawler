# Spécifications techniques — GridCrawler

> Ce document décrit l'architecture et les conventions de code **telles qu'observées sur la branche `dev`** (v0.5.7), la version la plus aboutie du projet — c'est la référence à utiliser, pas `master` (v0.4.6, figée, version livrée pour la game jam). Les sections « Recommandation » sont des propositions, pas des règles déjà en vigueur — à discuter au cas par cas plutôt qu'à appliquer en bloc rétroactivement.

## 1. Stack technique

- **Langage** : Lua (version LuaJIT embarquée par LÖVE2D).
- **Framework/moteur** : [LÖVE2D](https://love2d.org/) (`love.*` API : `love.graphics`, `love.audio`, `love.filesystem`, `love.timer`, `love.mouse`, `love.keyboard`).
- **Pas de gestionnaire de paquets** (pas de LuaRocks) : zéro dépendance externe, tout le code est écrit à la main — y compris le moteur de sérialisation (`wile.lua`, voir §2.8) et le chargement de maps Tiled (pas de bibliothèque type STI).
- **Éditeurs d'assets** : Paint.NET pour les sprites (fichiers `.pdn` sources conservés à côté des `.png` exportés), Tiled pour la conception des niveaux (`.tmx`), avec export `.lua` **effectivement chargé au runtime** pour le boss et la boutique (voir §2.6).
- **Environnement de dev** : VSCode + extension `lua-local` (`.vscode/launch.json`), diagnostics Lua configurés pour reconnaître les globales `love`, `self`, `trim`, `wile` (`.vscode/settings.json`) — identique à `master`, non modifié sur `dev`.
- **Debug** : support de `lldebugger` (variable d'env `LOCAL_LUA_DEBUGGER_VSCODE`) et de `mobdebug` (argument `-debug`), voir racine de [main.lua](../main.lua). En complément, plusieurs touches de debug actives uniquement en `DevMode()` dans `screens/gamescreen.lua` (`F1` toggle debug, `F2` reset acte Savonnette, `F4` téléportation niveau boss, `KP*`/`KP/` changement de niveau).
- **Build/packaging** : script batch [build.cmd](../build.cmd) — inchangé par rapport à `master`.

## 2. Architecture générale

### 2.1 Cycle de vie LÖVE2D

Le point d'entrée est [main.lua](../main.lua), qui implémente les callbacks standards LÖVE2D (`love.load`, `love.update(dt)`, `love.draw()`, `love.keypressed(key)`) — structure inchangée par rapport à `master`. `dt` reste clampé à `1/60` max. `love.load()` charge en plus le module `wile` (§2.8) et initialise le système de Bravoure (`require("engine.Bravoure.bravoure").init()`).

### 2.2 `ScreenManager` — machine à états des écrans

Fonctionnement inchangé (`if/elseif` sur une chaîne, pas de pile d'écrans). Un écran supplémentaire existe : `"BRAVOURE"` (liste des actes). Les transitions `NEWGAME` et `NEXTLEVEL` déclenchent désormais aussi `DATA.DeleteSave()` (la sauvegarde temporaire de boutique n'a plus de sens une fois qu'on redescend réellement dans le donjon, voir §2.7).

### 2.3 Pattern des écrans (`screens/`)

Contrat à 4 fonctions inchangé (`load/update/draw/keypressed`, voir [`screens/_newscreen.lua`](../screens/_newscreen.lua)).

### 2.4 Pattern des objets de jeu (`gameobjects/`)

Toujours pas de POO à métatables : le pattern **factory + fermetures** décrit pour `master` reste la référence (`ItemManager.create` → surcharge de champs par chaque `gameobjects/*.lua`). Quelques évolutions notables :

- `ItemManager.create` accepte désormais un paramètre optionnel `onTop` : insère l'objet en tête de la liste interne au lieu de la fin, pour forcer son affichage par-dessus les autres (utilisé par `gameobjects/page.lua` pour que les pages restent visibles sous du loot empilé).
- `item.initStats`/`item.initMobStats` appliquent un **coefficient de niveau** aux PV et à l'ATK de base d'un monstre : `coef = item.level * 0.5 + 0.5` (niveau 1 → ×1.0, niveau 2 → ×1.5, niveau 3 → ×2.0). C'est ce qui alimente le système de monstres à 3 niveaux de puissance.
- `item.onDie` et `item.aggroSound` sont désormais des **méthodes virtuelles par défaut** (no-op) fournies par `ItemManager.create`, surchargées par les mobs qui en ont besoin (incrément d'un compteur `Bravoure`, son d'alerte spécifique) — auparavant définies au cas par cas seulement.
- **`item.hit` est du code mort** : ce champ est défini par convention sur pratiquement tous les gameobjects (souvent vide, parfois appelant `ItemManager.doAttack`), mais **il n'est jamais invoqué nulle part dans le moteur** (vérifié par recherche exhaustive des sites d'appel). Le combat réel passe systématiquement par un appel direct à `ItemManager.doAttack(...)` depuis l'objet attaquant lui-même (`gameobjects/sword.lua:50`, `gameobjects/spell.lua`, `gameobjects/pics.lua`, l'IA des mobs dans `itemManager.lua:248`) — jamais via `target.hit(attacker)`. Ne pas supposer que surcharger `item.hit` a un quelconque effet ; `item.walkOver`, en revanche, **est** bien appelé activement (`itemManager.lua:304`, `player.lua:344`, `gamescreen.lua`).
- Nouvel état `MOBSTATES.MANAGED` : les mobs dans cet état sont ignorés par la FSM générique `item.updateState` — utilisé par le boss, qui a sa propre machine à états dédiée (§2.5).
- Le template [`gameobjects/_newObject.lua`](../gameobjects/_newObject.lua) reste le point de départ pour créer un nouvel objet, avec le même rappel en commentaire d'ajouter le `require` dans `engine/itemManager.lua`.
- Même pattern pour les auras via [`gameobjects/_newAura.lua`](../gameobjects/_newAura.lua) → `AurasManager.create()`. Le constructeur accepte désormais une **icône** en 3e paramètre, affichée dans le HUD. `AurasManager.addAura` rafraîchit la durée d'une aura déjà active sur la cible plutôt que d'en empiler une seconde instance.

### 2.5 Boss — une FSM dédiée hors du pattern générique

`gameobjects/boss.lua` ne s'appuie pas sur l'IA à états générique des mobs (état `MOBSTATES.MANAGED`, voir §2.4). Il implémente sa propre machine à états (`item.atkStatus`) : `SEEK` (poursuite via pathfinding, réutilise `item.updateState` pour cette seule phase) → `PREPARE` (2s) → `ATTAQUE1` ou `ATTAQUE2` en alternance stricte (10s) → `REGEN` (7s, seule phase où le boss est attaquable) → retour à `SEEK`. Une invocation périodique de renforts (slims) tourne en parallèle sur un timer indépendant des phases d'attaque, avec une fréquence dépendant de la difficulté (`item.addPopTimer`, base 30s + bonus en facile/normal). Les renforts sont tous désactivés à la mort du boss.

Le boss utilise `gameobjects/spell.lua` (`ItemManager.newSpell`) comme projectile générique pour ses deux types d'attaque (motif dispersé à angles aléatoires vs. motif rotatif en 3 branches + cercles statiques) — un sort inflige un léger dégât direct et une aura de statut aléatoire au contact du joueur.

### 2.6 Chargement de maps Tiled au runtime

Contrairement à `master` (où les `.tmx` n'étaient que des artefacts de conception, jamais lus par le jeu), `dev` charge réellement des maps exportées en Lua depuis Tiled pour le **boss** (`maps/boss.lua`) et la **boutique** (`maps/shop.lua`) :

- `engine/dungeonBuilder.lua` expose `this.buildFromTiled(path)` : lit `map.width`/`map.height`, crée une "room" fictive unique couvrant toute la carte (pour rester compatible avec le pathfinder, pensé pour des salles), puis boucle sur les `layers` de l'export Tiled.
- `engine/tile.lua` expose `addLayerToMap`, qui interprète chaque layer selon son nom : `items` instancie des gameobjects via une table de correspondance id Tiled → factory (définie localement dans `buildFromTiled`), `player` positionne le spawn, `deco`/`wallup` sont stockés à part (`map[x][y].upperQuad`) pour être dessinés **après** le joueur (effet de profondeur, le joueur passe visuellement "derrière" ces éléments), les autres layers déterminent mur/sol via des listes d'ids codées en dur — avec un `error()` explicite si un id Tiled inconnu est rencontré, pour éviter les oublis silencieux lors de l'édition d'une map.
- `maps/outside.tmx` reste, lui, non chargé dynamiquement (rendu via image statique `images/outside.png`), donc le pipeline Tiled n'est pas encore généralisé à tous les écrans qui ont un `.tmx`.

### 2.7 Système de sauvegarde et de progression

Trois mécanismes distincts, tous construits sur le moteur de sérialisation de `wile.lua` (§2.8) sauf les options (format texte historique) :

| Fichier | Portée | Écrit par | Effacé par |
|---|---|---|---|
| `options.sav` | Préférences utilisateur (volume, plein écran, échelle, touches) | `screens/optionsscreen.lua` (`OPTIONS.save/load`), inchangé depuis `master` | jamais automatiquement |
| `keys.sav` | Checkpoints permanents par difficulté (niveau 4/7/Boss), avec snapshot de stats | `gameobjects/player.lua` (`Player.addKey`), déclenché depuis `screens/gamescreen.lua` à l'arrivée sur le niveau concerné | jamais automatiquement |
| `game.sav` | Progression temporaire (niveau, or, stats, timers par niveau) | `engine/data.lua` (`DATA.SaveGame`), appelé à chaque achat ou sortie de boutique | `DATA.DeleteSave()`, appelé sur `NEWGAME` et `NEXTLEVEL` |
| `bravoure.sav.txt` | État des actes de bravoure débloqués | `engine/Bravoure/bravoure.lua` (`Bravoure.save`), à chaque changement de statut d'un acte | jamais automatiquement |

`Player.keys` est indexé par une clé texte combinant le numéro de checkpoint et la difficulté (ex. `"normal2"`). `Player.useKey(gridNumber)` restaure intégralement le snapshot pris au moment de l'obtention de la clé (et non l'état courant du joueur) — c'est le mécanisme qui permet de "recommencer" à un palier avec les stats qu'on y avait, pas les stats actuelles.

### 2.8 `wile.lua` — utilitaires globaux et moteur de sérialisation

Sur `master`, les fonctions utilitaires (`trim`, `wile.display2decimale`, `wile.boolToStr`, les extensions de `table`/`math`) étaient définies directement dans `main.lua`. Sur `dev`, elles ont été extraites dans un fichier dédié [`wile.lua`](../wile.lua) (chargé via `require("wile")`), qui ajoute surtout une **brique d'infrastructure nouvelle** :

- `table.serialize(val, name, skipnewlines, depth)` : sérialise récursivement une table Lua (types `table`/`number`/`string`/`boolean`) en une chaîne `return { ... }` réinjectable.
- `table.save(tab, filename)` / `table.load(filename)` : écrit/relit ce format via `love.filesystem`. C'est ce moteur générique qui alimente `keys.sav` et `bravoure.sav.txt` (`game.sav` et `options.sav` gardent, eux, un format texte ligne-par-ligne fait main, plus ancien).
- Quelques ajouts mineurs : `wile.display1decimale`, `wile.nvl` (équivalent de `NVL` façon SQL, renvoie `""` si `nil`).

Les fonctions restantes (`math.dist`, `math.sign`, `math.impair`, `DevMode`) restent définies directement dans `main.lua`. Le pattern général (tables globales enrichies sans `local`) n'a pas changé — seule l'organisation en fichiers a été clarifiée.

### 2.9 `engine/Bravoure/` — système d'achievements

Module indépendant, un fichier par acte de bravoure, tous chargés explicitement (ordre important, car il détermine l'ordre de sauvegarde) par `Bravoure.init()` (`engine/Bravoure/bravoure.lua`), lui-même appelé dans `love.load()` et à chaque `restartGame()`.

- Un acte est un objet créé par `Bravoure.create(name)` : statut (`ACTE_NA` / `ACTE_LOST` / `ACTE_WIN`), compteur optionnel (`counter`/`countToReach` pour les actes à seuil), horodatage d'obtention, état d'affichage temporaire (notification visible ~15s après déblocage), et un flag `toSave` (les 3 notifications liées à l'obtention d'une clé de checkpoint utilisent le même widget visuel mais ont `toSave = false` — elles ne comptent pas comme un des 20 actes listés dans `screens/bravourescreen.lua`).
- API par acte : `.lost()` (passe en échec, seulement si pas déjà gagné), `.reset()` (repasse à `ACTE_NA`, seulement si en échec — utilisé pour les actes réinitialisables par niveau), `.increment(value)` (pour les actes à compteur), `.achived()` *(faute d'orthographe assumée dans le code)* (validation définitive, joue un son, sauvegarde immédiatement).
- Les déclenchements sont dispersés dans le code métier concerné plutôt que centralisés : `engine/itemManager.lua` (dégâts/mort), `engine/aurasManager.lua` (statuts actifs), `gameobjects/*.lua` (`onDie` de chaque mob), `screens/shopscreen.lua` (achats), `screens/outside.lua` (bilan de fin de partie).
- **Bug connu** : `engine/Bravoure/kill100zombies.lua` compare son propre compteur au seuil (`countToReach`) de `kill100vampires` au lieu du sien — sans conséquence observable car les deux valent 100.

### 2.10 Modules du moteur (`engine/`) — vue d'ensemble mise à jour

| Fichier | Rôle |
|---|---|
| `assets.lua` | Chargement centralisé des images/sons. `TILESIZE = 16`. `Assets.draw` reste le point de passage unique pour dessiner un sprite. |
| `animation.lua` | Animation par bande de frames — inchangé. |
| `dungeonBuilder.lua` | Génération procédurale des niveaux 1-9 (salles + corridors), **plus** `buildFromTiled` (§2.6) pour le boss et la boutique, **plus** `createBoss()` (placement du boss et des pages dans sa salle), **plus** `deployPieces()` (répartition de l'or total du niveau sur les objets lootables, dans une fourchette globale). Génération des pics revue (contrainte de motif de murs environnants + distance minimale entre pics). |
| `pathfinder.lua` | A* — inchangé (heuristique de Manhattan, diagonales supportées). |
| `tile.lua` | Fabrique de tuiles, **plus** `addLayerToMap` (§2.6) et une palette de sol qui varie selon des paliers de niveaux (1-3 / 4-6 / 7-9+Boss). |
| `itemManager.lua` | Cœur du gameplay — factory générique, boucle globale, IA FSM des mobs, `ItemManager.doAttack` centralisant le combat. Évolutions : coefficient de niveau (§2.4), état `MANAGED`, `getItem(name)`/`getPics()` utilitaires, gestion d'un alpha custom par item (fondu de mort du boss), affichage des points de niveau au-dessus des mobs. |
| `aurasManager.lua` | Système générique de buffs/debuffs, **plus** icône par aura et rafraîchissement au lieu d'empilement (§2.4). |
| `inventory.lua` | Inventaire 4×4 avec stack — inchangé. |
| `gui.lua` | HUD générique. `drawProgressBar` rendu public/réutilisable (barre de vie du boss), ajout de tooltips (`hints`) sur les boutons. |
| `effects.lua` | Texte de dégâts flottant, camera shake, effet de loot — inchangé. |
| `data.lua` | Balance statique (`LEVELMAX = 10`, stats des 5 types de monstres + boss, ratios de difficulté, quotas d'or par niveau), **plus** `DATA.SaveGame/LoadGame/DeleteSave/SaveExists` pour la sauvegarde de progression temporaire (§2.7). Toujours pas de sérialisation de la balance elle-même, uniquement de l'état de partie. |
| `Bravoure/bravoure.lua` | Système d'achievements (§2.9). |

### 2.11 Pipeline d'assets

Inchangé dans ses grandes lignes par rapport à `master` (spritesheet unique, fichiers `.pdn` sources conservés à côté des `.png`, polices préchargées en globales dans `main.lua`). Différence principale : les fichiers `.tmx`/`.lua` de `maps/boss` et `maps/shop` sont désormais un vrai pipeline de contenu chargé dynamiquement (§2.6), alors que `maps/outside.tmx` reste un artefact de conception non branché (rendu via PNG statique).

## 3. Conventions de code observées

Les conventions générales restent celles décrites pour `master` — indentation 4 espaces, commentaires en français / identifiants en anglais, `camelCase` pour fonctions/variables locales, `PascalCase` pour les singletons globaux, `SCREAMING_SNAKE_CASE` pour les constantes, préfixe `new<Nom>` pour les factories, fichiers "template" préfixés `_`. Voir §3 de la version précédente de ce document (conservée ci-dessous pour référence) — rien n'a fondamentalement changé sur `dev`, à l'exception de :

- L'extraction de `wile.lua` (§2.8), qui réduit légèrement le contenu de `main.lua` sans changer le pattern (toujours des tables globales enrichies).
- L'apparition d'un vrai (petit) moteur de sérialisation Lua générique (`table.serialize/save/load`), première brique du projet qui ne soit pas écrite en pur "au cas par cas".
- Le pattern factory + fermeture reste strictement suivi, y compris pour les nouveautés (boss, spell, grid, squelette, vampire, auras) — aucune dérive vers les métatables.

### 3.1 Style général

- **Indentation** : 4 espaces.
- **Commentaires en français**, identifiants en anglais.
- **Naming** : `camelCase` (fonctions/variables locales), `PascalCase` (singletons globaux : `ItemManager`, `GUI`, `DATA`, `Assets`, `Inventory`, `AurasManager`, `Effects`, `OPTIONS`, `ScreenManager`, `GameOver`, `Bravoure`), `SCREAMING_SNAKE_CASE` (constantes : `TILESIZE`, `LEVELMAX`, `MAX_PAGES`, `MOBSTATES.WALK`). Factories en `new<Nom>`.
- **Fichiers template** préfixés `_` (`_newObject.lua`, `_newAura.lua`, `_newscreen.lua`).

### 3.2 Modules et portée

- Singletons globaux (`NomDuSystème = {}` sans `local`) pour tous les systèmes transverses.
- Fichiers de `gameobjects/` en `local this = {}`, n'exposant que leur fonction factory attachée à un système global externe.
- Variables globales nombreuses assignées sans namespace (`TILESIZE`, `WIDTH`, `HEIGHT`, `SCALE`, `Player`, `Map`, `Font20/32/16/8`, `MUSICPLAYER`, `MOBSTATES`, `WALL/FLOOR/CORRIDOR`, `LEVELMAX`, `MAX_PAGES`, et désormais `Boss`).

### 3.3 Interfaces informelles (duck typing)

Convention de champs-fonctions systématiques (`item.hit`, `item.walkOver`, `item.update`) — mais voir §2.4 : `item.hit` n'est en réalité **jamais dispatché par le moteur**, contrairement à `item.walkOver` et `item.update` qui le sont activement. Pas de vérification d'interface à la création.

### 3.4 Extensions des tables natives Lua

`table.contains`, `table.removeAll`, `table.removeFromValue`, `math.dist`, `math.sign`, `math.impair` (désormais dans `wile.lua`, §2.8), plus les nouvelles `table.serialize/save/load`.

## 4. Dette technique et fragilités connues

À garder en tête avant de modifier le code concerné :

1. **`Player.def` non branché** dans le calcul de dégâts (`ItemManager.doAttack`, `engine/itemManager.lua:414`) — stat affichée et achetable mais sans effet. *(Le bug historique de `master` sur la difficulté "Normale" est, lui, corrigé : `engine/itemManager.lua:417-423` utilise désormais un `if/elseif` correct par palier de difficulté.)*
2. **`item.hit` est du code mort générique** (§2.4/§3.3) : présent sur la quasi-totalité des gameobjects (y compris les nouveaux : boss, squelette, vampire, grid, spell) mais jamais appelé. À nettoyer ou à documenter clairement comme vestige si un nouveau contributeur cherche à l'utiliser.
3. **Bug mineur dans `engine/Bravoure/kill100zombies.lua`** (§2.9) : compare son compteur au seuil d'un autre acte. Sans impact observable actuellement (seuils identiques) mais fragile si les seuils divergent un jour.
4. **`Assets.boss_fire_anim`** : les quads `animFire` et `animPrepareFire` du boss pointent vers les mêmes coordonnées de spritesheet (`engine/assets.lua`) — probablement un sprite de préparation d'attaque jamais dessiné distinctement, à vérifier visuellement si l'identification des phases du boss doit être améliorée.
5. **Code mort / debug non nettoyé, hérité de `master`** :
   - `screens/gamescreen.lua` : condition `if GameOver then` teste la table elle-même (toujours vraie) au lieu de `GameOver.status`.
   - `screens/bravourescreen.lua` porte encore un commentaire TODO obsolète (« insérer dans les require de main.lua ») alors que c'est déjà fait.
6. **Pipeline Tiled partiel** : `buildFromTiled` n'est utilisé que pour le boss et la boutique ; `maps/outside.tmx` reste un artefact de conception non chargé (rendu via PNG statique) — incohérence à clarifier si de nouveaux niveaux à contenu fixe sont ajoutés.
7. **README désynchronisé** : le TODO « porte et clef » n'a pas été mis à jour pour refléter le système de clés/checkpoints réellement implémenté (voir specs fonctionnelles §14.2).
8. **Aucun test automatisé** dans le projet.

## 5. Recommandations pour les évolutions futures

- **Corriger ou documenter explicitement `item.hit` comme mort** avant d'ajouter un nouveau gameobject qui compterait dessus par erreur — le risque de confusion est réel puisque la convention laisse penser qu'il fait partie du contrat actif (comme `walkOver`, qui lui l'est).
- **Brancher `Player.def` dans `ItemManager.doAttack`** avant d'ajouter de nouvelles mécaniques dont l'équilibrage dépendrait d'une défense fonctionnelle (nouveaux monstres, nouveau boss, nouvelle difficulté) — sinon la stat continuera d'être un piège pour le joueur (achetable mais inutile).
- **Continuer à suivre le pattern factory + fermeture** pour tout nouvel objet/aura, et le pattern FSM dédiée (comme pour le boss) pour toute nouvelle entité au comportement trop spécifique pour la FSM générique des mobs — ce sont les deux patterns qui ont bien scalé jusqu'ici sur des ajouts de contenu conséquents (boss, 2 mobs, 2 auras, système de sorts).
- **Généraliser `buildFromTiled`** à `outside.tmx` si de nouveaux contenus fixes sont prévus pour cet écran, plutôt que de maintenir deux pipelines de contenu (image statique vs Tiled dynamique) en parallèle sans raison forte.
- **S'appuyer sur `table.save`/`table.load` (`wile.lua`)** pour toute nouvelle donnée à persister plutôt que de réinventer un format texte ligne-par-ligne comme le fait encore `game.sav`/`options.sav` — le moteur générique existe déjà et est plus robuste à l'ajout de nouveaux champs.
- **Mettre à jour le README** (TODO obsolète sur porte/clé) au moment où l'on retouche de toute façon la documentation ou le système de progression, pour éviter la confusion entre l'intention d'origine et ce qui a été réellement construit.
- **Garder l'indentation à 4 espaces et les conventions de nommage en place** (§3.1) pour tout nouveau code ; pas de linter/formatter configuré actuellement — en installer un (ex. `luacheck`, `StyLua`) resterait une amélioration low-risk si le projet continue de grossir.
