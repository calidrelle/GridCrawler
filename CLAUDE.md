# CLAUDE.md

Guide pour travailler sur **GridCrawler** avec Claude Code.

## Le projet

GridCrawler est un dungeon crawler 2D vue du dessus, en grille, développé en **Lua** avec le framework **[LÖVE2D](https://love2d.org/)**. Créé à l'origine pour la Game Jam #24 de GameCodeur, codé entièrement à la main sur un projet solo, sans système de build moderne ni dépendances externes (pas de package manager Lua).

- Dépôt : https://github.com/calidrelle/GridCrawler
- Page itch.io : https://wile.itch.io/gridcrawler
- Version actuelle : voir [version.txt](version.txt)

### Branches

- **`master`** : version livrée à la fin de la game jam (v0.4.6). Figée, ne pas l'utiliser comme référence pour le développement.
- **`dev`** *(branche de travail actuelle)* : évolution bien plus aboutie (v0.5.7) — boss de fin, nouveaux monstres, système d'achievements ("actes de bravoure"), checkpoints par difficulté, sauvegarde de progression, niveaux chargés depuis Tiled. **C'est la branche à utiliser comme base pour toute nouvelle évolution.**

Pour la spécification complète du gameplay et de l'architecture technique, voir le dossier [specs/](specs/) (rédigé à partir de `dev`) :
- [specs/spec-fonctionnelles.md](specs/spec-fonctionnelles.md) — ce que fait le jeu, mécaniques de gameplay
- [specs/spec-techniques.md](specs/spec-techniques.md) — comment c'est construit, conventions de code, dette technique connue

## Lancer le jeu

Le jeu nécessite [LÖVE2D](https://love2d.org/) installé (référencé dans `.vscode/launch.json` sous `C:/Program Files/LOVE/love.exe`).

- **Lancer** : `love.exe .` depuis la racine du projet (ou F5 dans VSCode avec l'extension `lua-local` — voir `.vscode/launch.json`).
- **Debug pas à pas** : le jeu détecte `LOCAL_LUA_DEBUGGER_VSCODE` et `mobdebug` en argument `-debug` ([main.lua](main.lua) racine, hors module).
- **Mode dev** : `DevMode()` (défini dans [main.lua](main.lua)) est `true` tant que `README.md` est présent à côté de l'exécutable — c'est-à-dire toujours vrai en lançant depuis les sources, faux dans un build packagé. Débloque des touches de debug en jeu (voir [specs/spec-techniques.md](specs/spec-techniques.md)) : `F1` affichage debug, `F2` reset de l'acte "Savonnette", `F4` téléportation au niveau boss, `KP*`/`KP/` pour changer de niveau à la volée.
- **Build/packaging** : [build.cmd](build.cmd) génère un `.love` puis un `.exe` Windows autonome à partir de `love.exe`. Nécessite `love.exe` installé dans `c:\program files\love\` et le JDK (`jar`) dans le PATH.

## Tests automatisés

Les tests tournent **dans LÖVE lui-même** (pas d'installation de Lua ni de bibliothèque) : en session de test, `main.lua` charge le jeu normalement puis lance [tests/runner.lua](tests/runner.lua) au lieu d'afficher le jeu, et quitte avec un code de sortie.

- **Lancer** : `python scripts/run_tests.py` (≈ 2 s). Options : `--filter=texte` (seulement les tests dont le nom contient ce texte), `--update-snapshots` (réécrit les références, voir plus bas). Code de sortie : 0 tout passe, 1 un test échoue, 3 erreur Lua au lancement, 2 LÖVE ne répond plus. Le script lance `lovec.exe . --test` sans fenêtre console (chemin modifiable par la variable `LOVEC`).
- **Session de test** ([testsession.lua](testsession.lua), lu par [conf.lua](conf.lua) et [main.lua](main.lua)) : active avec `--test` ou `GRIDCRAWLER_TEST=1`, sans effet sur une partie normale. Sauvegardes dans l'identité séparée `GridCrawler-tests` (`%APPDATA%/LOVE/GridCrawler-tests`, jamais celles du joueur), fenêtre 1280x768 placée en (210, 207) pour laisser le chat visible, son coupé, manette non initialisée. Premier plan gardé par le jeu, sauf s'il était à une vidéo YouTube (rendu ; forçage `GRIDCRAWLER_FOCUS=1` garder / `0` rendre). Une erreur Lua écrit la pile et quitte (code 3) au lieu de laisser l'écran d'erreur de LÖVE ouvert.
- **Écrire un test** : un fichier `tests/test_*.lua` (chargé automatiquement) qui appelle `T.test("ce qui est vérifié", function() ... end)` avec les assertions de [tests/t.lua](tests/t.lua) (`eq`, `near`, `ok`, `isNil`, `notNil`, `raises`, `between`). Avant chaque test, [tests/fixture.lua](tests/fixture.lua) remet tout l'état global à zéro (DATA, OPTIONS, Player, ItemManager, auras, actes, sauvegardes, graines aléatoires) et relâche toutes les touches. Outils : `Fixture.buildLevel(niveau, difficulté, graine)` / `buildBossLevel` (niveaux reproductibles), `Fixture.mapFromRows({...})` (petite carte à la main : `#` mur, `.` sol), `Fixture.press(touches...)` (touches maintenues simulées via `love.keyboard.isDown`), `Fixture.simulate(secondes, dt, fonction)`.
- **Ce qui est couvert** : niveau 1, tests unitaires (combat, monstres et IA, auras, actes, sauvegardes, pathfinding, tuiles, joueur, utilitaires) ; tests de fumée de chaque écran (via les vrais `love.update`/`love.draw`) ; simulations (20 s de jeu, cycle complet du boss) ; niveau 2, références de génération : [tests/test_snapshots.lua](tests/test_snapshots.lua) compare l'empreinte texte ([tests/fingerprint.lua](tests/fingerprint.lua)) de donjons à graine fixe aux fichiers de [tests/snapshots/](tests/snapshots/).
- **Changement voulu de la génération** (ou de l'ordre des tirages aléatoires) : les références échouent ; relancer avec `--update-snapshots`, puis **relire le diff** de `tests/snapshots/` avant de committer.
- **Bugs connus** : les tests figent le comportement actuel sans figer les bugs listés dans todo.txt. Pour corriger un bug : écrire d'abord un test qui le montre (il échoue), puis corriger (il passe).
- Les tests ne remplacent pas une partie jouée pour le rendu, le ressenti et l'équilibrage.

### Captures d'écran (harnais persistant)

Pour vérifier un rendu (éclairage, HUD...) sans jouer : `python scripts/shot.py scène [scène...] [--out=dossier]` lance le jeu en session de test avec `--shot=scène` ; [tests/shots.lua](tests/shots.lua) prépare une scène reproductible, joue 30 images à pas fixe par la vraie boucle du jeu, capture l'écran (`love.graphics.captureScreenshot`) et quitte. L'image est copiée dans `--out` (défaut `%TEMP%/gridcrawler-shots`) et son chemin affiché ; la lire avec l'outil Read.

- Scènes : `level:niveau:graine` (défaut 2:5), `torch:niveau:graine` (joueur sous la torche la plus proche du spawn), `boss:graine`, `shop:niveau`, `options`. Options à la suite : `nolight` (éclairage coupé), `wait=N` (images avant la capture). Ex. `python scripts/shot.py torch:7:3 torch:7:3:nolight`.
- **Faire grandir ce harnais** : une vérification visuelle qui a besoin d'une autre scène l'ajoute dans `tests/shots.lua` (table `scenes`) et la laisse en place, plutôt que d'écrire un harnais temporaire dans `main.lua`.

## Architecture en un coup d'œil

- **[main.lua](main.lua)** : point d'entrée, boucle `love.load/update/draw/keypressed`, et `ScreenManager` (machine à états simple par nom de chaîne : `MENU`, `SPLASH`, `TUTO`, `GAME`, `NEWGAME`, `NEXTLEVEL`, `OPTIONS`, `KEYS`, `QUIT`, `VENDOR`, `OUTSIDE`).
- **[engine/](engine/)** : systèmes transverses (génération de donjon procédurale + chargement de maps Tiled, pathfinding A*, gestion des objets/mobs, inventaire, GUI, effets, assets, config de balance).
- **[engine/Bravoure/](engine/Bravoure/)** : système d'achievements ("actes de bravoure"), un fichier par acte, plus le module `bravoure.lua`.
- **[gameobjects/](gameobjects/)** : chaque fichier est une factory produisant un objet de jeu (mob, décor, item, sort). Copier `_newObject.lua` ou `_newAura.lua` pour en créer un nouveau — et penser à l'enregistrer dans `engine/itemManager.lua`.
- **[screens/](screens/)** : chaque écran suit le contrat `load/update/draw/keypressed` défini par `_newscreen.lua`.
- **[maps/](maps/)** : `boss.tmx`/`boss.lua` et `shop.tmx`/`shop.lua` sont de véritables exports Tiled **chargés dynamiquement** au runtime (contrairement à `master` où les `.tmx` n'étaient que des outils de conception). `outside.tmx` reste, lui, non chargé (rendu via image statique).
- **[wile.lua](wile.lua)** : utilitaires globaux (dont un petit moteur de sérialisation `table.save`/`table.load` utilisé pour toutes les sauvegardes).

Voir [specs/spec-techniques.md](specs/spec-techniques.md) pour le détail des patterns et des conventions.

## Sauvegardes (3 fichiers distincts, à ne pas confondre)

- `options.sav` : préférences (volumes général / musique / effets, plein écran, échelle, mapping clavier, éclairage). Toujours existé.
- `keys.sav` : **checkpoints permanents par difficulté**, posés en atteignant les niveaux 4, 7 et Boss. Ne s'efface jamais automatiquement.
- `game.sav` : sauvegarde temporaire de progression de la partie en cours (écrite à chaque visite du magasin), effacée dès qu'on redescend dans le donjon ou qu'on démarre une nouvelle partie.
- `bravoure.sav.txt` : état des 20 actes de bravoure débloqués.

Détail complet dans [specs/spec-fonctionnelles.md](specs/spec-fonctionnelles.md) §8-9.

## Conventions de collaboration

- Les tâches à faire (et faites) sont suivies dans [todo.txt](todo.txt) : c'est là qu'on note les idées et les bugs connus, pas dans le README (qui renvoie vers ce fichier). Ne pas supprimer `README.md` pour autant : `DevMode()` dépend de sa présence.
- Le code existant est en anglais (identifiants) avec des commentaires en français — rester cohérent avec l'existant.
- Avant de considérer une tâche terminée : lancer les tests automatisés (voir « Tests automatisés » ci-dessus), et en ajouter pour ce qui a changé. Le rendu, le ressenti et l'équilibrage se vérifient en plus en lançant le jeu.
- Le projet n'a pas de linter/formatter configuré. Respecter le style en place (indentation 4 espaces, conventions de nommage — voir specs techniques) plutôt que d'introduire un style différent localement.
