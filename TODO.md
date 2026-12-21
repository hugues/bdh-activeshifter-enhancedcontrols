# Liste des choses à faire

changements requis pour la 0.8.2

## Branche main

### général
- [x] quand un bloc est déplié, une fine barre horizontale sombre doit matérialiser la séparation entre la partie qui reste toujours visible lorsque replié, et celle qui n’apparaît que quand il est déplié. cette barre doit laisser un espace suffisant entre le titre et la zone du dessous.
- [x] cette barre doit apparaitre à l’emplacement de la bordure du bas quand le bloc est déplié pour garder la même marge d’affichage

### blocs de paramètres
- [x] cliquer sur la zone d’affichage de la valeur permet d’ouvrir un éditeur numérique ou une liste enabled/disabled - en mode dynamique, ça change la valeur fallback. en mode manuel, ça change la valeur du paramètre. la boite d’edition ne doit pas disparaitre tant qu’on n’a pas cliqué ailleurs
- [x] cette valeur doit être en surbrillance avec la couleur de mise en évidence seulement si elle est retournée par une des formules dynamiques
- [x] l’ordre des éléments dans cette zone de titre doit être le suivant : bouton de repli, titre, espace vide, slide bar pour les valeurs numériques, boite de valeur retour courante, bouton toggle dynamic on/off, poignée de réordonnancement
- [x] la présentation de la slide bar et du bouton toggle doit être la même que pour les blocs conditionnels (même taille / forme / apparence / position / espacements)
- [x] le bouton de switch dynamique/manuel doit être grisé quand aucune condition dynamique n’est présente

### blocs conditionnels / valeur retour
- [x] préserver les blocs de filtre non pris en charge sur main et empêcher leur exécution
- [x] problème d’affichage : la couleur de fond des boutons rename/clone/delete doit correspondre à celle du bloc courant
- [x] les boutons d’action (rename/clone/etc..) doivent être affichés avec une petite marge sur la gauche par rapport au texte
- [x] l’ordre des éléments dans cette zone de titre doit être le suivant : bouton de repli, titre, boutons d’action (renommer / cloner / copier / supprimer) le cas échéant, espace vide, slide bar pour les valeurs numériques, boite de valeur retour courante, poignée de réordonnancement
- [x] les zones de saisie de valeur / fonctions doivent afficher les deux switches 123/fx sur leur droite, avec une mise en évidence de celui qui est actif
- [x] les zones d’affichage de la valeur courante doivent afficher l’état valeur/fx quand le bloc est replié, et cet état doit figurer en trame de fond à l’intérieur de cette zone, sur la droite, sans modifier sa taille. cette affichage est purement informatif. sa couleur doit rester discrète pour ne pas gêner la lecture de la valeur. cela ne s’applique qu’aux blocs de valeur retour.
- [x] cliquer sur la boite de valeur courante ouvre l’éditeur de formule ou un popup de saisie de valeur numérique.
- [x] toutes les zones de saisie d’une valeur booléenne destinée à choisir entre l’état disabled/enabled doivent proposer une dropbox qui propose soit "Enabled" soit "Disabled" au lieu d’une simple case à cocher ou d’un toggle switch. exceptions : les toggle switch pour basculer entre le mode dynamique ou non ne doivent pas être modifiés, ainsi que les toggle switch pour activer/désactiver un bloc return/condition/etc
- [x] la boite d’edition ne doit pas disparaitre tant qu’on n’a pas cliqué en dehors de la boite ou de tout élément qu’elle contient - comme une liste déroulante. un appui sur échap permet également de fermer cette boite d’édition
- [x] les blocs conditionnels doivent afficher la même icone de repli que celle utilisée sur le bloc paramêtre
- [x] les boutons renommer / cloner / supprimer doivent s’afficher juste à droite du texte
- [x] les zones de valeur retour doivent êtres évaluées seulement si les conditions parentes sont actives ou vraies.
- [x] les valeurs erronées doivent être mentionnées par "Erreur" en rouge et celles qui sont vides doivent être mentionnées par "N/A" en gris
- [x] quand une formule est en erreur, le survol de la zone de valeur permet d’afficher l’erreur complète dans une infobulle

## branche filter

merge prévu en 0.9.0
tout travail sur la branche filter doit obligatoirement commencer par un merge de la branche main dans filter, si besoin.

changements requis pour la 0.9.1:
### blocs filtre avec une courbe

- [ ] l’affichage de la courbe ne doit pas dépasser 500px en largeur.
- [ ] les parametres min/max doivent être proposés sur la droite de la courbe (ou en dessous si l’espace ne le permet pas)
- [ ] les valeurs min max en sortie sont affichées sur la premiêre ligne,
- [ ] les valeurs min max en entrée sur la deuxème ligne
- [ ] en dessous des valeurs min/max figure une barre affichant la valeur courante de la courbe en entrée ou sortie selon le cas. ces deux barres doivent étre systématiquement affichées l’une au dessus de l’autre, permettant d'un simple coup d’œil de visualiser les valeurs entrée et sortie correspondante


## En cours de réflexion – ne pas traiter

- [ ] il faut pouvoir ajouter une valeur retour numérique dans les paramêtres booléens tels que haptics. cette valeur retour sera considérée comme False si == 0, True sinon. On doit pouvoir choisir entre les trois possibilités (123/fx ou bool)
- [ ] pour les paramètres numériques, on ne doit pas proposer le type booléen
