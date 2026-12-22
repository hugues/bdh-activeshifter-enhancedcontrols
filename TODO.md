# Active Shifter – Enhanced Controls

## Générique – Fichiers source

### Documentation
- [ ] un README.md générique au top-level :
  - [ ] Qu’est ce que c’est
  - [ ] rapport entre ce plugin et BDH (non-affilié, etc)
  - [ ] Fonctionnalités principales (avec captures d’écran)
  - [ ] fonctionnalités spécifiques
    - [ ] utilisation courbes (avec captures)
  - [ ] exemples
    - [ ] cas spécifiques à certains jeux (absence de contrôle utilisateur, truck sims, boîtes lentes..)
    - [ ] intégration streamdeck
  - [ ] des liens vers les autres parties, le reste doit se trouver dans un répertoire ./doc, avec un découpage comme suit
    - [ ] comment installer / désinstaller
    - [ ] comment développer
      - [ ] setup de l’environnement
      - [ ] process de développement
      - [ ] process de test
      - [ ] process de release

## Apparence

systématiquement utiliser cet ordre d’affichage par défaut :

1. effets haptiques
2. clutch biting point
3. grinding
4. retention
5. unengaged
6. engaged
7. spring

## Comportements génériques

- [ ] "supprimer" demande toujours une confirmation
- [ ] possibilité d’annuler des modifications
- [ ] possibilité de forcer le calcul d’un bloc
- [ ] tout changement d’affichage est enregistré (état déplié/replié, scrollbar, ...)

## Onglets

- [ ] Infos
- [ ] Effects
- [ ] Controls
- [ ] Properties

#### Onglet Infos
  - [ ] affiche la version courante
  - [ ] affiche un bouton avec la nouvelle version si disponible
  - [ ] affiche un lien vers la page de la nouvelle version si disponible
  - [ ] quand on clique sur le bouton, téléchargement direct avec barre de progression

#### Onglet Contrôles
  - [ ] affichage de chaque bloc de commandes sous forme de section correspondant à chaque effet/paramètre
  - [ ] la première section est "Général"
  - [ ] permet d’attribuer les commandes à chaque effet
    - [ ] si booléen : enable / disable / toggle
    - [ ] si numérique : increase / decrease
  - [ ] si numérique : permet de configurer la valeur du pas d’incrément/décrément
  - [ ] permet d’attribuer une commande pour activer/désactiver le mode dynamique pour chaque effet
  - [ ] permet d’attribuer une commande pour activer/désactiver totalement le plugin

## Onglet "Effets"

Configuration de chaque paramètre sous forme de blocs de configuration (groupes conditionnels, filtres, valeurs)

- [x] Il est possible de réorganiser les sections entre elles sans aucun impact fonctionnel

### Apparence

- [x] quand un bloc est déplié, une fine barre horizontale sombre doit matérialiser la séparation entre la partie qui reste toujours visible lorsque replié, et celle qui n’apparaît que quand il est déplié. cette barre doit laisser un espace suffisant entre le titre et la zone du dessous.

### blocs de paramètres
- [x] cliquer sur la zone d’affichage de la valeur permet d’ouvrir un éditeur numérique ou une liste enabled/disabled - en mode dynamique, ça change la valeur fallback. en mode manuel, ça change la valeur du paramètre. la boite d’edition ne doit pas disparaitre tant qu’on n’a pas cliqué ailleurs
- [x] cette valeur doit être en surbrillance avec la couleur de mise en évidence seulement si elle est retournée par une des formules dynamiques
- [x] l’ordre des éléments dans cette zone de titre doit être le suivant : bouton de repli, titre, espace vide, slide bar pour les valeurs numériques, boite de valeur retour courante, bouton toggle dynamic on/off, poignée de réordonnancement
- [x] la présentation de la slide bar et du bouton toggle doit être la même que pour les blocs conditionnels (même taille / forme / apparence / position / espacements)
- [x] le bouton de switch dynamique/manuel doit être grisé quand aucune condition dynamique n’est présente
- [ ] quand aucune condition dynamique n’est présente, un message "add effects" doit être affiché en gris foncé dans la zone dédiée aux effets
- [ ] ajouter un effet quand aucun effet n’était présent active automatiquement le mode dynamique

### blocs conditionnels / valeur retour / fitres
- [ ] préserver les blocs non pris en charge et empêcher leur exécution
- [ ] permettre la suppression des blocs non pris en charge
- [x] les boutons d’action (rename/clone/etc..) doivent être affichés avec une petite marge sur la gauche par rapport au texte
- [ ] quand un titre est en cours de renommage, les boutons d’action doivent être masqués
- [x] l’ordre des éléments dans cette zone de titre doit être le suivant : bouton de repli, titre, boutons d’action (renommer / cloner / supprimer) le cas échéant, espace vide, slide bar pour les valeurs numériques, boite de valeur retour courante, poignée de réordonnancement
- [ ] les zones de saisie de valeur / fonctions doivent afficher les deux switches 123/fx sur leur droite, avec une mise en évidence de celui qui est actif au niveau de la couleur du texte
- [ ] les zones d’affichage de la valeur courante doivent afficher l’état valeur/fx quand le bloc est replié, et cet état doit figurer en trame de fond à l’intérieur de cette zone, complètement sur la droite, sans modifier sa taille. cet affichage est purement informatif. sa couleur doit être en gris très foncé pour ne pas gêner la lecture de la valeur. cela ne s’applique qu’aux blocs de valeur retour.
- [x] cliquer sur la boite de valeur courante ouvre l’éditeur de formule ou un popup de saisie de valeur numérique.
- [x] toutes les zones de saisie d’une valeur booléenne destinée à choisir entre l’état disabled/enabled doivent proposer une dropbox qui propose soit "Enabled" soit "Disabled" au lieu d’une simple case à cocher ou d’un toggle switch. exceptions : les toggle switch pour basculer entre le mode dynamique ou non ne doivent pas être modifiés, ainsi que les toggle switch pour activer/désactiver un bloc return/condition/etc
- [x] la boite d’edition ne doit pas disparaitre tant qu’on n’a pas cliqué en dehors de la boite ou de tout élément qu’elle contient - comme une liste déroulante. un appui sur échap permet également de fermer cette boite d’édition
- [x] les blocs conditionnels doivent afficher la même icone de repli que celle utilisée sur le bloc paramêtre
- [ ] les boutons renommer / cloner / supprimer doivent s’afficher juste à droite du texte, en respectant une marge de 5 pixels
- [x] les zones de valeur retour doivent êtres évaluées seulement si les conditions parentes sont actives ou vraies.
- [ ] il est possible de forcer l’évaluation d’une zone valeur retour en maintenant la souris appuyée pendant 500ms dessus
- [ ] le survol d’une zone valeur de retour la met en évidence avec la couleur d’accentuation à 33%
- [ ] les valeurs erronées doivent être mentionnées par "Erreur" en rouge et gras et celles qui sont vides doivent être mentionnées par "N/A" en gris
- [x] quand une formule est en erreur, le survol de la zone de valeur permet d’afficher l’erreur complète dans une infobulle
- [ ] les titres de chaque bloc doivent être précédés d’une icône en fonction du type de bloc : 
  - [ ] un embranchement pour les blocs conditionnels
  - [ ] une sinusoïde pour les fitres
  - [ ] une flêche retour pour les valeurs de retour

#### blocs filtre avec une courbe

- [ ] l’affichage de la courbe ne doit pas dépasser 500px en largeur.
- [ ] les parametres min/max doivent être proposés sur la droite de la courbe (ou en dessous si l’espace ne le permet pas)
- [ ] les valeurs min max en sortie sont affichées sur la premiêre ligne,
- [ ] les valeurs min max en entrée sur la deuxème ligne
- [ ] en dessous des valeurs min/max figure une barre affichant la valeur courante de la courbe en entrée ou sortie selon le cas. ces deux barres doivent étre systématiquement affichées l’une au dessus de l’autre, permettant d'un simple coup d’œil de visualiser les valeurs entrée et sortie correspondante

## En cours de réflexion – ne pas traiter

- [ ] il faut pouvoir ajouter une valeur retour numérique dans les paramêtres booléens tels que haptics. cette valeur retour sera considérée comme False si == 0, True sinon. On doit pouvoir choisir entre les trois possibilités (123/fx ou bool)
- [ ] pour les paramètres numériques, on ne doit pas proposer le type booléen
