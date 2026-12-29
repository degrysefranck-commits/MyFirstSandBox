# La Famille en Or — le jeu

Un jeu de soirée jouable dans le navigateur, inspiré du jeu télévisé : deux équipes,
des questions posées à 100 personnes, trois erreurs autorisées, et un vol qui peut
tout faire basculer. Chaque famille **tape sa réponse au clavier** ; l'application
reconnaît la réponse du tableau et crédite les points.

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

## Version iOS

`ios/` contient le même jeu en application iOS native (SwiftUI, iOS 17), avec les mêmes
règles et la même banque de questions. Sur un Mac avec Xcode :

```bash
open ios/FamilleEnOr.xcodeproj
```

puis `⌘R` sur un simulateur iPhone. Le moteur, la reconnaissance des réponses et les sons
sont vérifiés automatiquement contre `app.js` (`bash ios/verification/run-checks.sh`).
Détails, prérequis et publication : [ios/README.md](ios/README.md).

## Déroulé d'une partie

1. **Accueil** : nommer les deux équipes, puis lancer la partie.
2. **Manches 1 à 3** : trois questions tirées au hasard par manche, avec des
   multiplicateurs de **×1**, **×2** puis **×3**.
3. **Question** : la famille dont c'est le tour tape sa réponse puis valide. Si elle
   figure au tableau, la ligne se révèle et les points s'ajoutent à la banque ; sinon
   c'est une erreur. La banque n'est attribuée qu'à la fin de la question.
4. **Trois erreurs** : l'équipe adverse peut tenter un **vol**. Une seule réponse :
   réussie, elle empoche la banque ; ratée, la banque reste à l'équipe qui jouait.
5. **Face à face final** : cinq questions, les deux équipes saisissent leur réponse à
   tour de rôle, sans qu'elle soit dévoilée. Réponses identiques, points doublés ; une
   réponse absente du tableau rapporte zéro.
6. **Résultats** : les points du face à face s'ajoutent aux manches, la meilleure
   famille repart avec la couronne.

Une équipe commence une question sur deux : le tableau alterne automatiquement.

## Saisie des réponses

La barre de saisie sous le tableau indique toujours **à quelle famille de répondre**.
La famille tape sa proposition puis valide avec `Entrée` (ou le bouton **Valider**) :

- **réponse trouvée** : la ligne se révèle, les points entrent dans la banque ;
- **déjà trouvée** : la proposition est signalée, sans erreur supplémentaire ;
- **absente du tableau** : c'est une erreur (trois erreurs déclenchent le vol) ;
- en **face à face**, la réponse est enregistrée sans être affichée : le second joueur
  tape la sienne sans la voir, puis les deux réponses sont comparées.

La reconnaissance ignore la casse, les accents, la ponctuation et les articles
(« le », « la », « dans », « un »…), accepte les phrases (« je pense que c'est le
canapé ») et tolère une petite faute de frappe. Chaque réponse peut aussi embarquer des
synonymes (`aliases`), par exemple « boulot » pour « Au travail ».

Les propositions de la question s'affichent en pastilles sous le champ (✓ trouvée,
✗ refusée, ↺ déjà dite).

## Commandes de l'animateur

| Action | Bouton | Raccourci |
| --- | --- | --- |
| Valider la réponse tapée | **Valider** | `Entrée` |
| Vider le champ de saisie | — | `Échap` |
| Révéler une réponse à la main | clic sur la ligne du tableau | `1` à `9` |
| Enregistrer une erreur | **Erreur** | `X` |
| Passer la main à l'autre équipe | **Changer d'équipe** | — |
| Annuler la dernière action | **↶ Annuler** | — |
| Révéler toutes les réponses et clôturer | **Tout révéler** | — |
| Question suivante | **Question suivante** | `Entrée` |

Le clic sur une ligne reste disponible pour corriger un synonyme manquant, et
**↶ Annuler** défait la dernière proposition (révélation, erreur ou pastille).

Le bouton 🔊 coupe ou réactive les sons du jeu (synthétisés dans le navigateur, aucun
fichier audio). Les noms d'équipes et le réglage du son sont mémorisés dans le
navigateur (`localStorage`).

## Intro et générique de Noël

Le lancement d'une partie affiche une **intro animée d'environ sept secondes** en version
Noël : rideau qui s'ouvre, faisceaux de projecteurs, **présentateur en silhouette coiffé
d'un bonnet de père Noël** (SVG animé), guirlande lumineuse, **neige qui tombe**, titre
« Édition spéciale Noël » et familles annoncées sur fond vert sapin, le tout calé sur un
**générique de Noël** (clochettes de traîneau, carillon et contrebasse synthétisés en
WebAudio).

- **Passable** à tout moment : bouton « Passer », `Échap`, `Entrée` ou clic sur le fond.
- **Voix d'annonce** : la synthèse vocale du navigateur lance « Bienvenue dans La Famille
  en Or, spécial Noël ! » si le son est actif (silencieux sinon, et coupée si l'on passe
  l'intro).
- Le plateau reste **inerte** pendant l'intro, puis la saisie reprend le focus.
- En `prefers-reduced-motion`, l'intro est écourtée, la neige désactivée et les animations
  neutralisées.

La vidéo et le générique du vrai jeu télévisé sont protégés, et aucune personne n'est
filmée : tout est généré (CSS, SVG, WebAudio), sans fichier audio ou vidéo. La partie
enchaîne ensuite sur les bruitages de bonne réponse, d'erreur, de vol et de victoire.

## Structure du projet

```
index.html          les trois écrans (accueil, plateau, résultats)
style.css           décor de plateau, tableau des réponses, responsive
app.js              moteur de jeu (manches, banque, erreurs, vol, face à face)
data/questions.js   banque de questions et de réponses
favicon.svg         icône du site
ios/                application iOS native du même jeu (voir ios/README.md)
```

Aucune dépendance : ni framework, ni étape de compilation, ni requête réseau en dehors
des polices Google Fonts. La version iOS n'ajoute aucune dépendance non plus : uniquement
SwiftUI, `Foundation` et `AVFoundation`.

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
            { text: "Dans le canapé", points: 26, aliases: ["sofa", "divan"] },
            { text: "Dans la voiture", points: 21, aliases: ["bagnole", "auto"] }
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

`aliases` est optionnel : il liste les formulations acceptées en plus du texte affiché
(synonymes, variantes sans article, sigles). Deux réponses d'une même question ne
doivent pas partager le même alias, sinon la reconnaissance retiendrait la première.

## Publication

Le dépôt est publié par GitHub Pages depuis la branche `main` : chaque commit sur `main`
met le site à jour, sans workflow ni génération de fichiers.

Deux précautions, GitHub Pages servant les fichiers avec un cache de 10 minutes :

- les feuilles et scripts sont appelés avec un numéro de version (`style.css?v=3`,
  `app.js?v=3`) : **l'incrémenter à chaque mise à jour**, sinon un visiteur peut garder
  l'ancien JavaScript alors que la page est déjà à jour ;
- la page ne contient **aucun `<form>`** (ni à l'accueil, ni pour la saisie) : tout est
  traité au clic et à la touche `Entrée`, ce qui évite qu'une soumission native recharge
  le site et renvoie à l'accueil.

## Mentions

Hommage non officiel au jeu télévisé *La Famille en Or* ; aucune affiliation avec la
production ni les ayants droit. Les questions et les réponses sont des créations
originales.
