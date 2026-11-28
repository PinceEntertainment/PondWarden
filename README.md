# Pond Warden (prototype)

Jeu de gestion cosy : tu transformes un petit étang en domaine de pêche.
![Capture du prototype](docs/capture.png)

Ce dépôt contient le **premier prototype jouable**, fait avec **Godot 4** (GDScript).
La suite du projet, étape par étape, est dans la [feuille de route](ROADMAP.md).

But du prototype : vérifier que la boucle de base est amusante.
Les pêcheurs arrivent, paient leur licence, pêchent, puis repartent avec un avis.
Toi, tu fixes le prix, tu construis des pontons, tu rempoissonnes et tu surveilles la santé de l'étang.

## Lancer le jeu (pas à pas)

1. **Installe Godot 4** : va sur <https://godotengine.org/download>, prends la version **standard** (pas « .NET »),
   version 4.4 ou plus récente. C'est un simple fichier à décompresser, sans installation.
2. **Récupère le projet** : sur la page GitHub du dépôt, bouton vert **Code** → **Download ZIP**, puis décompresse-le.
   (Ou, si tu utilises Git : `git clone` du dépôt.)
3. **Ouvre Godot**. Dans le gestionnaire de projets, clique sur **Importer**, choisis le fichier
   `project.godot` qui se trouve dans le dossier décompressé, puis **Importer et éditer**.
   Si Godot propose de convertir le projet vers une version plus récente, accepte.
4. **Lance la partie** avec la touche **F5** (ou le bouton ▶ en haut à droite de l'éditeur).

## Langue et monnaie

Le jeu est en **anglais** par défaut, avec une traduction **française**. Le bouton **FR / EN** en haut à droite
change de langue à tout moment, sans perdre la partie, et le choix est gardé pour la prochaine fois.
La monnaie est le **dollar** ($15 en anglais, 15 $ en français). Les tailles restent en cm et en kg.

Pour corriger une traduction : `scripts/i18n.gd` contient tous les textes, anglais à gauche, français à droite.

## Comment jouer

**Le départ** : tu rachètes un petit étang laissé à l'abandon. L'eau est trouble (santé 40 %), les roseaux ont
envahi les bords, des déchets traînent partout et il n'y a que trois vieux pontons. Des poissons sauvages y vivent
déjà (espèces et nombre tirés au hasard à chaque partie), mais **personne ne sait lesquels** : commande une étude.


- **Barre du bas** : choisis un outil (survole une icône pour voir son nom et son prix), puis clique sur la carte.
  La case survolée devient verte si c'est possible, rouge sinon (la raison s'affiche au-dessus de la barre).
  - *Creuser* / *Remblayer* : 1 $ la case, on peut **glisser la souris** pour en faire plusieurs.
  - *Ponton* : un poste de pêche sur la berge. **Un pêcheur par ponton** : pas de ponton libre = client perdu.
  - *Plantes* et *Aérateur* : améliorent la santé de l'eau chaque nuit.
  - *Banc*, *Poubelle* : confort et moins de déchets. *Boutique d'appâts*, *Buvette* : commerces qui rapportent.
  - *Nettoyer* : ramasse les déchets autour du curseur. Chaque déchet est recyclé et rapporte 4 $ : au départ,
    nettoyer l'étang donne un petit coup de pouce (environ 350 $). Les déchets salissent l'eau et font fuir
    les clients ; les pêcheurs en laissent un peu en partant, l'agent d'entretien en ramasse 10 par jour.
  - *Démolir* : rembourse la moitié du prix.
- **Le bouton Gestion et les icônes à droite de la barre** (ou la touche **G**) ouvrent la fenêtre de gestion :
  - *Prix* : licences no kill et kill, quota de la licence kill, prix de la buvette et de la boutique.
    À côté de chaque prix, l'avis des clients (bon marché, correct, cher...).
  - *Alevins* : achat chez le pisciculteur, **alevins** (pas chers, il faut attendre qu'ils grandissent) ou
    **adultes** (prêts à être pêchés), avec le **nombre** de son choix. 14 espèces en vente, certaines débloquées par la note.
  - *Étang* : la taille de l'étang, les **études piscicoles** et les records.
    *Sondage rapide* (80 $) : quelques filets, donne les espèces courantes et un nombre approximatif (±40 %).
    *Inventaire complet* (300 $) : pêche électrique, toutes les espèces, nombre (±12 %), taille moyenne, plus gros
    poisson et nourriture utilisée. Les chiffres sont ceux du jour de l'étude : l'étang continue d'évoluer.
    Une espèce attrapée par un pêcheur devient aussi « connue ».
  - *Employés* : garde-pêche, agent d'entretien, accueil (salaires payés chaque soir).
  - *Finances* : recettes et dépenses du jour par poste, historique des journées et des mois, emprunt bancaire.
  - *Avis* : la note de l'étang et les derniers avis des pêcheurs, avec leur commentaire.
  - *Objectifs* : ce que la note débloque.
- **Les poissons ne se voient pas** : leur présence se devine aux ronds dans l'eau, aux bulles et aux éclaboussures.
- **Chaque poisson a sa taille** : il grandit selon la saison et la nourriture, jusqu'à la taille adulte de son espèce.
  **Petit étang = petits poissons** : les grandes espèces (carpe, brochet, silure, esturgeon...) n'atteignent qu'une
  partie de leur taille normale dans un petit étang (62 % au départ, affiché dans l'onglet Étang). Creuse pour
  agrandir l'étang et leur donner de la place. Les petites espèces (gardon, ablette) sont peu touchées.
  Environ 6 poissons sur 1000 ont les gènes d'un géant : ils deviennent **légendaires** (1,3 à 1,5 fois la taille
  normale, jamais plus).
- **L'écosystème** : chaque nuit les poissons grandissent, les carnassiers (perche, brochet, sandre, black-bass,
  silure, anguille) mangent les poissons plus petits qu'eux, et au printemps chaque espèce fraie à son mois.
  Les jeunes survivent mieux avec des plantes et des roseaux, et s'il reste de la nourriture. Trop de poissons :
  ils grandissent mal et l'eau se dégrade. Carpes, brochets, esturgeons et truites se reproduisent peu ou pas :
  il faut en remettre. Les truites meurent l'été.
- **Clique sur un pêcheur** pour voir sa fiche : licence, humeur, ce qu'il pense et toutes ses prises (taille et poids).
  Pendant la pêche, les pêcheurs disent ce qu'ils pensent dans une petite bulle.
- **Les pêcheurs** ont chacun une tenue tirée au hasard et une technique (coup, feeder, carpe, leurre) qui change
  leurs attentes. Certains trichent : sans licence, poisson gardé en no kill, quota dépassé, anguille gardée.
  Seul le **garde-pêche** les attrape et encaisse les amendes (50 à 150 $). Brochet, sandre et black-bass ont une
  taille légale : en dessous, il faut relâcher.
- **Les habitués** ont toujours la même tenue : Papi Marcel (le matin), Kévin le carpiste (le soir, deux cannes posées),
  Léo l'apprenti, Sophie la compétitrice (débloquée à 4 étoiles) et le braconnier (bonnet noir, ne paie jamais).
- **La note** (étoile en haut) est la moyenne des avis des 30 derniers pêcheurs. Chaque avis dépend des prises,
  de la propreté, du confort et du prix, avec des priorités différentes selon la technique. Elle attire plus ou
  moins de monde et débloque des constructions.
- **Le temps** : une journée dure de 6 h à 22 h (environ 2 min à vitesse x1) et se termine par un **bilan**.
  4 journées font un mois (bilan mensuel), 48 journées une saison de pêche (bilan annuel). La partie commence en mars.
  La lumière suit l'heure : aube fraîche, journée douce, soirée dorée puis crépuscule.
- **Les visiteurs** : environ 14 par jour pour un étang à 3 étoiles en été, plus ou moins selon la note, le prix
  de la licence la moins chère et la saison (peu en hiver). Ils arrivent surtout le matin et en début d'après-midi.

Raccourcis : **Espace** = pause, **1 / 2 / 3** = vitesse x1 / x2 / x4, **G** = gestion, **R** = tourner la construction (banc, poubelle, boutique, buvette...), **molette** = zoomer / dézoomer
(jusqu'à x2,5), **clic molette maintenu**, **flèches** ou **ZQSD** = déplacer la vue quand on a zoomé, **Échap** = fermer la fenêtre
ouverte, **clic droit** = revenir à l'outil Observer.

## Modifier l'équilibrage

Toutes les valeurs (argent de départ, prix, coûts, salaires, amendes, déblocages, visiteurs,
durée d'une journée…) sont regroupées en haut du fichier `scripts/game.gd`. La biologie des espèces (taille,
croissance, frai, prix chez le pisciculteur, nourriture, chance de géant) est en haut de `scripts/pond.gd`. Les attentes de chaque type de
pêcheur et leurs commentaires sont en haut de `scripts/fisher.gd`, les horaires des habitués en haut de `scripts/main.gd`. Change un nombre, relance avec F5, et teste.

## Organisation des fichiers

| Fichier | Rôle |
|---|---|
| `scripts/game.gd` | État de la partie : argent, temps, santé, note, visiteurs, bilans, achats de poissons |
| `scripts/pond.gd` | Les poissons, un par un : espèces, tailles, croissance, prédation, reproduction, records |
| `scripts/main.gd` | La carte en grille, les outils de construction, l'arrivée des pêcheurs |
| `scripts/fisher.gd` | Un pêcheur : licence, pêche, triche éventuelle, satisfaction et avis |
| `scripts/look.gd` | Tenues des pêcheurs, pièce par pièce, et tenues fixes des habitués |
| `scripts/guard.gd` | Le garde-pêche : rondes, contrôles et amendes |
| `scripts/water_life.gd` | La vie de l'étang : remous, bulles, éclaboussures (les poissons ne sont jamais montrés) |
| `scripts/build_layer.gd` | Dessin des arbres, de l'accueil et des constructions |
| `scripts/i18n.gd` | Traduction française de tous les textes (le jeu est écrit en anglais) |
| `scripts/hud.gd` | Interface : barres, panneau de gestion, bilan, aide |
| `assets/sprites/` | Graphismes pixel art provisoires |
| `tools/generate_sprites.py` | Script qui a généré ces graphismes (remplace-les librement par les tiens, mêmes noms et tailles) |
| `tools/smoke_test.gd` | Test automatique : simule 15 journées en accéléré (`godot --headless -s tools/smoke_test.gd`) |
| `tools/eco_test.gd` | Test de l'écosystème sur 5 ans de jeu (`godot --headless -s tools/eco_test.gd`, ajouter `-- achats` pour tester avec des carnassiers achetés) |
