# La Famille en Or — le jeu

Un jeu de soirée jouable dans le navigateur, inspiré du jeu télévisé : deux équipes,
des questions posées à 100 personnes, trois erreurs autorisées, et un vol qui peut
tout faire basculer.

Site 100 % statique (HTML/CSS/JS, aucun build, aucun serveur, aucun compte) publié par
GitHub Pages.

## Jouer

En ligne : [degrysefranck-commits.github.io/MyFirstSandBox](https://degrysefranck-commits.github.io/MyFirstSandBox/)

En local :

```bash
python3 -m http.server 8000
```

Puis [http://localhost:8000](http://localhost:8000). Le site fonctionne aussi en ouvrant
directement `index.html` dans le navigateur.

## Déroulé d'une partie

1. **Accueil** : nommer les deux équipes, puis lancer la partie.
2. **Manches 1 à 3** : trois questions tirées au hasard par manche, avec des
   multiplicateurs de **×1**, **×2** puis **×3**.
3. **Question** : l'animateur clique chaque réponse trouvée par l'équipe au tableau.
   Les points s'ajoutent à la banque ; la banque n'est attribuée qu'à la fin de la question.
4. **Trois erreurs** : l'équipe adverse peut tenter un **vol**. Une seule réponse :
   réussie, elle empoche la banque ; ratée, la banque reste à l'équipe qui jouait.
5. **Face à face final** : cinq questions, les deux équipes répondent à tour de rôle.
   Réponses identiques, points doublés.
6. **Résultats** : les points du face à face s'ajoutent aux manches, la meilleure
   famille repart avec la couronne.

Une équipe commence une question sur deux : le tableau alterne automatiquement.

## Commandes de l'animateur

| Action | Bouton | Raccourci |
| --- | --- | --- |
| Révéler une réponse | clic sur la ligne du tableau | `1` à `9` |
| Enregistrer une erreur | **Erreur** | `X` |
| Passer la main à l'autre équipe | **Changer d'équipe** | — |
| Annuler la dernière action | **↶ Annuler** | — |
| Révéler toutes les réponses et clôturer | **Tout révéler** | — |
| Question suivante | **Question suivante** | `Entrée` |

Le bouton 🔊 coupe ou réactive les sons du jeu (synthétisés dans le navigateur, aucun
fichier audio). Les noms d'équipes et le réglage du son sont mémorisés dans le
navigateur (`localStorage`).

## Structure du projet

```
index.html          les trois écrans (accueil, plateau, résultats)
style.css           décor de plateau, tableau des réponses, responsive
app.js              moteur de jeu (manches, banque, erreurs, vol, face à face)
data/questions.js   banque de questions et de réponses
favicon.svg         icône du site
```

Aucune dépendance : ni framework, ni étape de compilation, ni requête réseau en dehors
des polices Google Fonts.

## Banque de questions

`data/questions.js` expose `window.QUESTION_BANK` :

```js
window.QUESTION_BANK = {
  rounds: [
    {
      multiplier: 1,
      questions: [
        {
          text: "Nous avons interrogé 100 personnes. Citez un endroit où l'on perd son téléphone.",
          answers: [
            { text: "Dans le canapé", points: 26 },
            { text: "Dans la voiture", points: 21 }
          ]
        }
      ]
    }
  ],
  final: [ /* questions du face à face */ ]
}
```

Chaque question propose 5 à 7 réponses dont les points totalisent 100. Les questions de
chaque manche sont mélangées à chaque partie : trois d'entre elles sont tirées par
manche, cinq pour le face à face. Pour enrichir le jeu, il suffit d'ajouter des entrées
dans `rounds[].questions` ou `final`.

## Publication

Le dépôt est publié par GitHub Pages depuis la branche `main` : chaque commit sur `main`
met le site à jour, sans workflow ni génération de fichiers.

## Mentions

Hommage non officiel au jeu télévisé *La Famille en Or* ; aucune affiliation avec la
production ni les ayants droit. Les questions et les réponses sont des créations
originales.
