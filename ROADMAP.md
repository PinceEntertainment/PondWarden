# Feuille de route de Pond Warden

On avance par étapes. **Une étape à la fois** : on ne passe à la suivante que quand son critère de fin est atteint.

**La règle** : une idée qui ne sert pas l'étape en cours va dans la liste [Plus tard](#plus-tard), sans discussion.
On la reprendra quand son étape arrivera.

État au 28 novembre 2026 : prototype Godot 4, environ 4 700 lignes de GDScript.

---

## Étape 1 : une boucle de base solide ← ON EST ICI

**Objectif** : nettoyer, découvrir les poissons, accueillir des pêcheurs, gagner de l'argent, réinvestir.

**Critère de fin** : les 30 premières minutes sont amusantes. Concrètement, un joueur qui découvre le jeu, sans
explication, comprend quoi faire dans les 2 premières minutes, a toujours une décision intéressante à prendre,
ne fait jamais faillite par incompréhension, et a envie de continuer au bout de 30 minutes.

**Déjà fait**
- Étang de départ négligé : eau trouble, roseaux, déchets, trois vieux pontons.
- Nettoyage qui rapporte (4 $ le déchet, environ 350 $ au total au départ).
- Poissons sauvages tirés au hasard et invisibles : sondage rapide (80 $) et inventaire complet (300 $).
- Pêcheurs qui arrivent, paient, pêchent et laissent un avis. Un pêcheur par ponton.
- Prix des licences (no kill, kill, quota) avec l'avis des clients sur chaque prix.
- Achat de poissons (alevins ou adultes), constructions de base, creuser et remblayer.
- Note de l'étang, bilan de fin de journée, finances, emprunt.
- Jeu en anglais et en français, zoom et déplacement de la caméra.

**Ce qui reste**
- [ ] **Faire une vraie partie test de 30 minutes** et noter chaque moment de doute, d'ennui ou de blocage.
- [ ] Guider les premières minutes : un fil d'objectifs simples au départ (nettoyer, faire une étude,
      accueillir 5 pêcheurs, construire un ponton...) au lieu du seul panneau d'aide.
- [ ] Vérifier l'argent sur les 30 premières minutes : ni trop serré (faillite), ni trop facile (plus de choix).
- [ ] Rendre visibles les conséquences des choix : pourquoi un pêcheur est parti, pourquoi la note baisse.
- [ ] Corriger les 3 frictions les plus gênantes trouvées pendant la partie test, puis refaire un test.

---

## Étape 2 : la progression

**Objectif** : donner envie de jouer la deuxième heure. Agrandir l'étang, avoir de plus gros poissons,
débloquer des espèces et des installations, avec des objectifs par palier.

**Critère de fin** : on voit son étang grandir et s'améliorer, et il y a toujours un prochain palier visible
qui donne envie de continuer.

**Déjà fait**
- Agrandir en creusant. Petit étang = petits poissons (62 % de la taille au départ).
- Poissons légendaires (environ 6 sur 1000).
- Déblocages par la note : boutique, buvette, aérateur, brochet, truite, sandre, black-bass, esturgeon, silure.
- Onglet Objectifs et records de l'étang.

**Ce qui reste**
- [ ] Des paliers clairs (par exemple : étang de village, étang réputé, domaine de pêche), avec une récompense
      à chaque palier.
- [ ] Une limite à l'agrandissement qui se débloque (achat de terrain voisin), pour que grandir soit un objectif.
- [ ] Des objectifs autres que la note : un record à battre, une espèce à installer, un nombre de visiteurs.
- [ ] Une sauvegarde de la partie (indispensable dès qu'on joue plus d'une session).

---

## Étape 3 : la profondeur

**Objectif** : que le jeu reste intéressant sur la durée. Écosystème, employés, habitués, événements, saisons.

**Critère de fin** : deux parties différentes donnent des étangs et des histoires différentes, et une saison
complète (48 journées) reste intéressante.

**Déjà fait** (beaucoup a été fait en avance)
- Écosystème complet : croissance, prédation, frai au printemps, nourriture, surpopulation.
- Employés : garde-pêche, agent d'entretien, accueil.
- Triche, contrôles et amendes ; tailles légales.
- Habitués : Papi Marcel, Kévin le carpiste, Léo, Sophie, le braconnier.
- Saisons et mois : affluence selon le mois, truites qui souffrent l'été, bilans mensuels et annuels.
- Quatre techniques de pêche avec des attentes différentes.

**Ce qui reste**
- [ ] Des événements : concours de pêche, orage, sécheresse, inspection, visite d'un journaliste.
- [ ] Des habitués qui évoluent (fidélité, histoires, demandes).
- [ ] Rééquilibrer l'écosystème et les employés une fois les étapes 1 et 2 stabilisées.

---

## Étape 4 : l'habillage

**Objectif** : que le jeu soit beau, agréable et présentable.

**Critère de fin** : on peut montrer le jeu à quelqu'un sans s'excuser (page Steam, vidéo, démo).

**Déjà fait**
- Pixel art provisoire généré, lumière qui suit l'heure, bulles et ronds dans l'eau.

**Ce qui reste**
- [ ] Graphismes définitifs (dans l'esprit du concept art).
- [ ] Sons et musique.
- [ ] Interface retravaillée, menu principal, options.

---

## Plus tard

Idées gardées de côté, à reprendre quand leur étape arrive. On ajoute ici tout ce qui ne sert pas l'étape en cours.

- Concours de pêche organisés par le joueur (étape 3).
- Météo qui change la pêche du jour (étape 3).
- Plusieurs étangs sur le même domaine (étape 2 ou après).
- Hébergement : gîte, camping pour carpistes (étape 2 ou 3).
- Hiver et gel de l'étang (étape 3).
- Succès, statistiques de fin de saison (étape 4).

---

## Prochaine action concrète

**Jouer une partie de 30 minutes, du début, et tenir un carnet de bord.**

Lancer une nouvelle partie, mettre un minuteur sur 30 minutes, et noter à chaque fois qu'on se dit
« je ne sais pas quoi faire », « je ne comprends pas pourquoi », « je m'ennuie » ou « c'est chouette ».
Noter l'heure dans la partie et l'argent à ce moment. À la fin, garder les 3 problèmes les plus gênants :
ce seront les 3 prochaines tâches, et rien d'autre.
