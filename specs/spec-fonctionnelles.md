# Spécifications fonctionnelles — GridCrawler

> Document décrivant le comportement du jeu **tel qu'il existe sur la branche `dev`** (v0.5.7), déduit de l'analyse du code source. `dev` est bien plus aboutie que `master` (la version livrée pour la game jam, v0.4.6, figée) — c'est la référence à jour. Sert de référence avant toute évolution fonctionnelle.

## 1. Concept

GridCrawler est un dungeon crawler 2D vue du dessus. Le joueur explore une succession de donjons générés procéduralement, combat des monstres, récupère de l'or et des objets, et doit trouver 8 pages cachées par niveau pour ouvrir la sortie et progresser vers le niveau suivant. Le manoir compte **10 niveaux** : 9 étages classiques générés procéduralement, plus un **niveau final dédié au boss**, conçu à la main dans Tiled. Le jeu se joue **entièrement au clavier**.

## 2. Boucle de jeu (game loop)

1. **Splash screen** → écran titre / **Menu principal**.
2. Le joueur choisit une difficulté (Facile / Normal / Difficile) et démarre une nouvelle partie, reprend une partie en cours si une sauvegarde temporaire existe (`game.sav`), ou accède directement à un magasin de difficulté déjà débloqué via ses clés (voir §9).
3. **Génération d'un donjon** (60×60 tuiles, étages 1-9) : salles rectangulaires reliées par des corridors, peuplées de monstres, de décor (tonneaux, coffres, tables, torches, pics) et d'objets à looter. Le niveau 10 (Boss) est chargé depuis une map Tiled fixe (`maps/boss.lua`), pas généré aléatoirement.
4. Le joueur explore, combat, looter, jusqu'à avoir récupéré les **8 pages** du niveau.
5. Une fois les 8 pages trouvées, la **grille de sortie s'ouvre** (le jeu prévient le joueur qu'il peut désormais sortir).
6. En sortant : passage par la **boutique** (achat d'améliorations avec l'or collecté, sauvegarde de la progression), puis génération du niveau suivant, joueur soigné à fond.
7. Au niveau 10, la sortie mène à l'écran **"OUTSIDE"** : fin de partie / victoire, avec bilan des actes de bravoure débloqués.
8. Si les PV du joueur tombent à 0 à tout moment : **Game Over**, retour au menu.

## 3. Écrans du jeu

| Écran | Rôle |
|---|---|
| Splash | Écran d'intro / logo au lancement, musique en fondu |
| Menu | Menu principal : nouvelle partie, reprendre, magasins débloqués par difficulté, actes de bravoure, options, quitter |
| Tuto | Écran d'explication des contrôles/mécaniques, y compris le fonctionnement de la sauvegarde |
| Game | Écran de jeu principal (exploration, combat) |
| Options | Réglages : volumes général, de la musique et des effets (crans de 10 % ; le général multiplie les deux autres ; chacun appliqué selon une courbe quadratique pour des crans réguliers à l'oreille), plein écran, éclairage d'ambiance (oui/non), échelle d'affichage, remapping des touches (dont l'affichage de la fiche perso) |
| Keys (options clavier) | Sous-écran dédié au remapping des touches |
| Vendor (boutique) | Achat d'améliorations de statistiques entre deux niveaux, accès aux grilles de checkpoint, point de sauvegarde |
| Bravoure | Liste des 20 actes de bravoure et de leur statut |
| Outside | Écran de fin de partie (victoire, après le niveau 10) |
| Quit | Écran de confirmation de sortie |

## 4. Personnage joueur

### Statistiques
- **PV (points de vie)** / **PV max**
- **ATK** (attaque)
- **DEF** (défense) — 2 au départ ; chaque point acheté en boutique au-delà réduit les coups reçus (voir §7)
- **Stamina** — ressource consommée pour sauter et tirer (attaquer), se régénère avec le temps
- **Or (po)** — monnaie collectée, dépensée en boutique
- **Vitesse de déplacement**

### Actions du joueur
- **Déplacement** au clavier (haut/bas/gauche/droite, touches remappables). En diagonale, la vitesse est normalisée (facteur ≈0,707) pour ne pas aller plus vite qu'en ligne droite.
- **Saut** : consomme de la stamina, permet d'éviter les dégâts des pièges à pics si le timing est bon.
- **Attaque** : tire une épée-projectile de courte portée dans la direction visée, consomme de la stamina. L'épée tourne visuellement vers la direction de tir.
- **Fiche personnage** : affichable à la demande (touche remappable, par défaut TAB) pendant le jeu, affichée en permanence dans la boutique.
- Le joueur affiche un **cadre rouge clignotant** quand ses PV passent sous 50% (effet visuel sinusoïdal).

### Mort
- À 0 PV : animation de mort jouée une fois, puis écran de Game Over avec option de rejouer (efface la sauvegarde temporaire `game.sav`, mais pas les clés de checkpoint `keys.sav`).

## 5. Ennemis

Cinq types de monstres, tous animés par une IA à états (déambulation → détection du joueur → poursuite avec pathfinding A* → combat au contact), plus un boss avec sa propre logique :

| Monstre | Profil |
|---|---|
| **Slim** | Le plus faible (PV et ATK bas) |
| **Goblin** | Rapide et offensif |
| **Zombie** | Résistant (PV élevés) mais lent ; inflige un effet de **Poison** à chaque coup |
| **Squelette** | Faibles dégâts directs mais inflige un effet de **Saignement** (dégâts sur la durée) |
| **Vampire** | Attaque rapide, inflige un effet de **Morsure** (ralentit la régénération de vie) |

Chaque monstre existe en **3 niveaux de puissance** (PV et ATK augmentent avec le niveau du monstre — coefficient appliqué à ses statistiques de base), et sa fréquence d'apparition dépend de l'étage atteint par le joueur (chaque type/niveau de monstre est associé à une plage d'étages où il peut apparaître). Un petit indicateur visuel (points) au-dessus de la barre de vie d'un monstre signale son niveau.

Chaque monstre a une portée de détection, une portée d'attaque et un temps de recharge entre deux coups. Un son d'alerte ("aggro") distinct par type de monstre est joué au moment où il repère le joueur.

## 6. Boss de fin (niveau 10)

Le dernier niveau est une salle unique, conçue à la main, contenant le boss et les 8 pages du niveau (toujours à trouver même au niveau boss).

- **Cycle de combat** : le boss alterne des phases de **poursuite**, de **préparation** (2s, son d'alerte), d'**attaque** (10s, invulnérable), puis de **régénération** (7s, attaquable), avant de revenir à la poursuite. Les deux types d'attaque s'alternent strictement d'un cycle à l'autre.
  - **Attaque 1** : salve de 10 à 45 projectiles ("sorts") envoyés à des angles aléatoires.
  - **Attaque 2** ("laser") : un motif de 3 branches tournantes (rotation continue, sens aléatoire à chaque déclenchement) combiné à deux cercles de projectiles statiques.
- **Invocations ("adds")** : indépendamment de ses phases d'attaque, le boss invoque périodiquement des slims en renfort. Ces adds meurent automatiquement quand le boss meurt.
- **Mort du boss** : effondrement progressif sur 8 secondes (fondu visuel), avant disparition définitive et ouverture de la sortie du manoir.
- Sa **barre de vie** est affichée dans le HUD, séparément des barres de vie des monstres classiques.
- Un projectile de boss touchant le joueur lui inflige un effet de statut aléatoire (poison, morsure ou saignement) en plus d'un léger dégât direct.

## 7. Combat

- Le joueur inflige des dégâts en touchant un monstre avec son épée-projectile ; les monstres infligent des dégâts au contact ; les objets destructibles (tonneaux/coffres) et les pièges à pics suivent le même système de dégâts centralisé.
- Chaque coup affiche un **texte de dégâts flottant**, et déclenche un **tremblement de caméra** si c'est le joueur qui encaisse le coup.
- Le calcul de dégâts dépend de l'ATK de l'attaquant, et pour les dégâts subis par le joueur, de la difficulté choisie (réduction en Facile et Normal, dégâts pleins en Difficile), puis de sa DEF : les coups reçus (monstres, boss, sorts, pics) sont divisés par `1 + 0,1 × (DEF − 2)`, soit −9 % avec 1 point acheté, −23 % avec 3, −33 % avec 5. La DEF de départ (2) est neutre ; le saignement l'ignore. Réglages : `DATA.DEF_BASE` et `DATA.DEF_COEF` (`engine/data.lua`).
- À la mort d'un monstre ou d'un objet destructible, du **loot** peut apparaître (or, objet, éventuellement une page). L'or total disponible sur un niveau est réparti à l'avance sur les objets lootables, dans une fourchette globale par niveau (indépendante du nombre d'objets).

## 8. Effets de statut (auras)

Système générique de buffs/debuffs à durée limitée, réappliquer une aura déjà active en rafraîchit simplement la durée (pas de cumul de plusieurs instances du même effet). Quatre effets implémentés :

- **Poison** (zombie) : ralentit fortement la régénération de la stamina du joueur pendant la durée de l'effet.
- **Morsure** (vampire) : ralentit fortement la régénération des PV du joueur pendant la durée de l'effet (icône violette).
- **Saignement** (squelette) : le seul effet à infliger des dégâts directs, au fil du temps (environ 1,5 dégât par seconde, avant le ratio de difficulté), que la DEF ne réduit pas.
- Chaque effet actif affiche une icône dédiée dans le HUD (sous la mini-carte), et la barre de vie du joueur change de couleur selon l'effet en cours (jaune-vert pour poison, violet pour morsure).

## 9. Inventaire, loot et objets

- **Inventaire** : grille 4×4 (16 emplacements), avec empilement (stack) des objets identiques.
- **Or (po)** : compteur séparé de l'inventaire, utilisé en boutique.
- **Pages** : objectif de collection par niveau (8 pages), comptées séparément, condition de déblocage de la sortie.
- **Décor destructible** : tonneaux et coffres, peuvent être détruits pour libérer de l'or et parfois une page.
- **Décor non interactif** : tables, grandes tables, livres, torches (obstacles / ambiance). Dans les étages générés, 1 ou 2 torches murales par salle, posées sur un mur qui borde son sol et espacées d'au moins 3 cases.
- **Éclairage d'ambiance** (option, actif par défaut) : la scène est légèrement assombrie et bleutée entre les lumières, et des halos chauds entourent le joueur, les torches (qui vacillent), le boss, les sorts (couleur selon leur effet) et l'or posé au sol. Seuls l'intérieur des salles, les couloirs et les murs qui les bordent sont éclairés ; la masse de mur au-delà reste à la lumière ambiante. Pour l'ambiance, pas pour la difficulté : le terrain reste bien visible partout.
- **Pièges à pics** : infligent des dégâts au joueur s'il marche dessus sans avoir sauté juste avant ; placement contrôlé pour n'apparaître que dans des couloirs directs et jamais trop rapprochés les uns des autres ; cooldown entre deux déclenchements sur le même piège.
- **Escalier / grille de sortie** : point de sortie du niveau, actif seulement une fois les 8 pages trouvées.

## 10. Boutique (Vendor) et grilles de checkpoint

Accessible entre deux niveaux, la boutique est désormais une véritable pièce conçue dans Tiled (plutôt qu'une carte vide avec un décor plaqué) :

- Le marchand propose **2 améliorations aléatoires** parmi : +1 PV max, +1 ATK, +1 DEF, +2% vitesse de déplacement, chacune coûtant **150 or**.
- **10% de chance** qu'aucune amélioration ne soit proposée.
- L'achat se fait par **proximité** du joueur près du comptoir (pas de clic), cohérent avec un jeu jouable entièrement au clavier. Chaque achat sauvegarde immédiatement la progression (voir §11).
- La boutique contient **3 grilles** menant respectivement au niveau 4, au niveau 7 et au niveau du Boss : une grille n'est utilisable que si le joueur possède la **clé** correspondante (voir §11) ; sinon un message l'indique. Utiliser une grille consomme la clé et saute directement au niveau visé.
- Un bouton **"Quitter"** sauvegarde la progression et retourne au menu.
- À la sortie de la boutique (en redescendant normalement), le joueur est **intégralement soigné** avant le niveau suivant.

## 11. Système de clés et de sauvegarde

Le jeu distingue trois formes de persistance, à ne pas confondre :

1. **Options** (`options.sav`) : préférences utilisateur (volumes, plein écran, échelle, mapping clavier, éclairage) — persistées comme dans la version d'origine.
2. **Clés de checkpoint** (`keys.sav`) : la première fois que le joueur atteint le niveau 4, le niveau 7, ou le niveau du Boss, il reçoit une **clé** pour ce palier, propre à la difficulté en cours. Chaque clé enregistre un instantané des statistiques du joueur à cet instant (niveau, PV max, ATK, DEF, vitesse, or). Ces clés sont **permanentes** : elles ne sont jamais effacées automatiquement et permettent depuis le menu principal d'accéder directement au magasin de la difficulté concernée, puis d'utiliser la grille correspondante en boutique pour reprendre directement à ce palier avec les statistiques figées au moment de son obtention. Recommencer une partie n'efface pas ces clés.
3. **Sauvegarde de progression** (`game.sav`) : sauvegarde temporaire, réécrite à chaque visite de la boutique (achat ou sortie), permettant de reprendre exactement où l'on s'était arrêté via le bouton "Reprendre" du menu (retour direct dans la boutique, pas dans le donjon). Cette sauvegarde est **effacée** dès que le joueur redescend réellement explorer un niveau, ou démarre une nouvelle partie — elle ne sert donc qu'à quitter et reprendre proprement entre deux niveaux, pas à sauvegarder en plein donjon.

En clair : on ne peut sauvegarder/quitter proprement qu'en boutique. Si l'application est fermée en plein donjon, la progression du niveau en cours est perdue au prochain lancement (retour à la dernière visite de boutique, ou au dernier checkpoint à clé si aucune sauvegarde temporaire n'existe).

## 12. Actes de bravoure (achievements)

Un système de 20 défis optionnels, consultables à tout moment depuis le menu (écran "Bravoure"), sauvegardés dans `bravoure.sav.txt`. Une fois débloqué, un acte est acquis définitivement (marqué avec sa date d'obtention) et une notification apparaît brièvement à l'écran. Certains actes ("Savonnette") sont réinitialisables à chaque niveau plutôt que sur toute la partie.

Exemples de catégories de défis :
- **Terminer le jeu dans une difficulté donnée** (Écuyer/Facile, Chevalier/Normal, Paladin/Difficile).
- **Terminer sans subir un effet de statut donné** (Gousse d'ail : sans morsure, Vacciné : sans poison, Sparadrap : sans saignement, Martyr à l'inverse pour avoir subi les 3 effets en même temps).
- **Terminer sans jamais être touché**, sur un niveau (Savonnette) ou sur toute la partie (Legolas), ou sans jamais être empalé par un piège (Nid douillet).
- **Économie** : ne rien acheter en boutique (Harpagon), amasser 1400 or au total (Grand Argentier), ramasser tout l'or d'un niveau (Mon Précieux).
- **Combat** : tuer 15 monstres par piège à pics (Empaleur), tuer un ennemi alors qu'il ne reste qu'1 PV au joueur (Sur le fil), tuer 100 monstres d'un type donné (un acte par type de monstre : slim, gobelin, zombie, vampire, squelette).

À noter : trois notifications supplémentaires liées à l'obtention des clés de checkpoint (§11) réutilisent le même système visuel mais ne comptent pas parmi les 20 actes listés dans l'écran dédié (elles ne sont pas sauvegardées comme des actes à part entière).

## 13. Difficulté

Trois niveaux sélectionnables au menu : **Facile, Normal, Difficile**. Affecte les dégâts subis par le joueur (réduction en Facile et Normal, aucune réduction en Difficile), ainsi que la fréquence des invocations du boss (invocations plus espacées en difficulté basse) et le nombre de pics générés par niveau. Les clés de checkpoint et les sauvegardes de progression sont propres à chaque difficulté.

## 14. Anomalies fonctionnelles connues

Ces points sont documentés ici pour information — à corriger ou assumer consciemment lors des prochaines évolutions :

1. Point du TODO d'origine toujours non implémenté : shader de lumière dynamique (idée bonus jamais réalisée).

## 15. Historique de la difficulté "Normale" (résolu)

Sur la branche `master`, un bug de copier-coller faisait que la difficulté "Normale" n'appliquait aucune réduction de dégâts (elle se comportait comme "Difficile"). **Ce bug est corrigé sur `dev`** : les trois niveaux de difficulté appliquent désormais chacun leur propre ratio de réduction de dégâts.
