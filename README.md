# Pond Warden (prototype)

Jeu de gestion cosy : tu transformes un petit étang en domaine de pêche.
![Capture du prototype](docs/capture.png)

Ce dépôt contient le **premier prototype jouable**, fait avec **Godot 4** (GDScript).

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

## Comment jouer

- **Barre du bas** : choisis un outil, puis clique sur la carte. La case survolée devient verte si c'est possible,
  rouge sinon (la raison s'affiche au-dessus de la barre).
  - *Creuser* : agrandit l'étang d'une case, à partir de la berge.
  - *Remblayer* : rebouche une case d'eau.
  - *Ponton* : un poste de pêche, sur la berge. **Un pêcheur par ponton** : pas de ponton libre = client perdu.
  - *Plantes* et *Aérateur* : améliorent la santé de l'eau chaque nuit.
  - *Démolir* : rembourse la moitié du prix.
- **Les poissons ne se voient pas** : leur présence se devine aux ronds dans l'eau, aux bulles (carpes, tanches)
  et aux éclaboussures (perches qui chassent). Plus il y a de poissons, plus l'eau s'anime.
- **Gestion** : prix de la licence, achat de poissons (gardon, tanche, perche, carpe), agent d'entretien.
- **Santé de l'étang** (jauge verte) : baisse avec les déchets des pêcheurs et la surpopulation de poissons.
  Sous 30 %, des poissons meurent.
- **Note** (étoile) : moyenne des avis des derniers pêcheurs. Plus elle est haute, plus il vient de monde.
  Un prix trop élevé, peu de prises ou un étang sale font baisser la note.
- **Une journée** dure de 6 h à 22 h, soit environ 1 min 30 à vitesse x1. Elle se termine par un **bilan**.
  La nuit, les poissons se reproduisent, les perches mangent des gardons et la santé de l'eau évolue.

Raccourcis : **Espace** = pause, **1 / 2 / 3** = vitesse x1 / x2 / x4, **clic droit** ou **Échap** = revenir à l'outil Observer.

## Modifier l'équilibrage

Toutes les valeurs (argent de départ, prix, coûts, reproduction des poissons, durée d'une journée…)
sont regroupées en haut du fichier `scripts/game.gd`. Change un nombre, relance avec F5, et teste.

## Organisation des fichiers

| Fichier | Rôle |
|---|---|
| `scripts/game.gd` | État de la partie : argent, temps, stock de poissons, santé, note, bilan, simulation de la nuit |
| `scripts/main.gd` | La carte en grille, les outils de construction, l'arrivée des pêcheurs |
| `scripts/fisher.gd` | Un pêcheur : accueil → ponton → pêche → départ et avis |
| `scripts/water_life.gd` | La vie de l'étang : remous, bulles, éclaboussures (les poissons ne sont jamais montrés) |
| `scripts/build_layer.gd` | Dessin des arbres, de l'accueil et des constructions |
| `scripts/hud.gd` | Interface : barres, panneau de gestion, bilan, aide |
| `assets/sprites/` | Graphismes pixel art provisoires |
| `tools/generate_sprites.py` | Script qui a généré ces graphismes (remplace-les librement par les tiens, mêmes noms et tailles) |
| `tools/smoke_test.gd` | Test automatique : simule 15 journées en accéléré (`godot --headless -s tools/smoke_test.gd`) |
