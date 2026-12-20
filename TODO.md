# Liste des choses à faire

changements requis pour la 0.8.2

## Branche main

### blocs de paramètres
[x] la slide bar dans le titre du bloc de paramêtre est trop grande. il faut réduire sa taille à environ 1/4 de la longueur totale
[x] la valeur courante du paramètre doit être affichée avec le même format que le bloc de valeur courante des les boites conditionnelles / return value
[x] cliquer sur cette boite permet d’ouvrir un éditeur numérique ou une liste enabled/disabled - en mode dynamique, ça change la valeur fallback. en mode manuel, ça change la valeur du paramètre.
[x] cette valeur doit être en surbrillance avec la couleur de mise en évidence seulement si elle est retournée par une des formules dynamiques
[x] l’ordre des éléments dans cette zone de titre doit être le suivant : bouton de repli, titre, espace vide, slide bar pour les valeurs numériques, boite de valeur retour courante, poignée de réordonnancement
[x] le bouton de switch dynamique/manuel doit être grisé quand aucune condition dynamique n’est présente

### blocs conditionnels / valeur retour
[x] problème d’affichage : la couleur de fond des boutons rename/clone/delete doit correspondre à celle du bloc courant
[ ] l’ordre des éléments dans cette zone de titre doit être le suivant : bouton de repli, titre, boutons d’action (renommer / cloner / copier / supprimer) le cas échéant, espace vide, slide bar pour les valeurs numériques, boite de valeur retour courante, poignée de réordonnancement
[ ] les zones de saisie de valeur / fonctions doivent afficher les deux switches 123/fx sur leur droite, avec une mise en évidence de celui qui est actif
[ ] les zones d’affichage de la valeur courante doivent également afficher ces deux switches quand le bloc est replié.
[ ] cliquer sur la boite de valeur courante ouvre l’éditeur de formule ou un popup de saisie de valeur numérique
[x] toutes les zones de saisie d’une valeur booléenne destinée à choisir entre l’état disabled/enabled doivent proposer une dropbox qui propose soit "Enabled" soit "Disabled" au lieu d’une simple case à cocher ou d’un toggle switch. exceptions : les toggle switch pour basculer entre le mode dynamique ou non ne doivent pas être modifiés, ainsi que les toggle switch pour activer/désactiver un bloc return/condition/etc
[x] les blocs conditionnels doivent afficher la même icone de repli que celle utilisée sur le bloc paramêtre
[ ] les boutons renommer / cloner / supprimer doivent s’afficher juste à droite du texte
[ ] les zones de valeur retour doivent toutes êtres évaluées. les valeurs erronées doivent être mentionnées par "Erreur" en rouge et celles qui sont vides doivent être mentionnées par "N/A" en gris. les blocs désactivés ne doivent pas être évalués

## branche filter

merge prévu en 0.9.0
changements requis pour la 0.9.1

### blocs filtre avec une courbe

[ ] l’affichage de la courbe ne doit pas dépasser 500px en largeur.
[ ] les parametres min/max doivent être proposés sur la droite de la courbe (ou en dessous si l’espace ne le permet pas)
[ ] les valeurs min max en sortie sont affichées sur la premiêre ligne,
[ ] les valeurs min max en entrée sur la deuxème ligne
[ ] en dessous des valeurs min/max figure une barre affichant la valeur courante de la courbe en entrée ou sortie selon le cas. ces deux barres doivent étre systématiquement affichées l’une au dessus de l’autre, permettant d'un simple coup d’œil de visualiser les valeurs entrée et sortie correspondante


## En cours de réflexion – ne pas traiter

[ ] il faut pouvoir ajouter une valeur retour numérique dans les paramêtres booléens tels que haptics. cette valeur retour sera considérée comme False si == 0, True sinon. On doit pouvoir choisir entre les trois possibilités (123/fx ou bool)
[ ] pour les paramètres numériques, on ne doit pas proposer le type booléen
