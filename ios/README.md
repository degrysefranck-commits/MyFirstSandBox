# La Famille en Or — application iOS

Application iOS native du jeu du dépôt : deux familles, cent personnes interrogées,
trois erreurs autorisées et un vol qui peut tout faire basculer. Mêmes règles et même
banque de questions que la version web, interface réécrite en SwiftUI.

## Prérequis

- un Mac avec **Xcode 16** ou plus récent ;
- **iOS 17** minimum (iPhone et iPad) ;
- aucune dépendance externe : pas de CocoaPods, pas de Swift Package.

## Lancer l'application

```bash
open ios/FamilleEnOr.xcodeproj
```

Choisir le schéma **FamilleEnOr**, un simulateur iPhone puis `⌘R`.

Sur un iPhone réel : *Signing & Capabilities*, sélectionner une équipe de signature et
remplacer `fr.familleenor.jeu` (`PRODUCT_BUNDLE_IDENTIFIER`) par un identifiant dont vous
disposez.

Ligne de commande :

```bash
xcodebuild -project ios/FamilleEnOr.xcodeproj -scheme FamilleEnOr \
  -destination 'platform=iOS Simulator,name=iPhone 15' build
```

## Contenu

```
FamilleEnOr.xcodeproj/     projet Xcode (cible unique, iOS 17, iPhone + iPad)
FamilleEnOr/App/           point d'entrée, GameStore (état observable), RootView
FamilleEnOr/Game/          modèles, reconnaissance des réponses, moteur, sons
FamilleEnOr/Audio/         lecture des sons synthétisés (AVAudioPlayer)
FamilleEnOr/Views/         accueil, plateau, tableau, résultats, intro, styles
FamilleEnOr/Resources/     questions.json, Assets.xcassets (icône, couleur d'accent)
verification/              vérifications reproductibles du moteur et des sons
tools/export-questions.js  exporte data/questions.js vers questions.json
```

La logique de jeu (`FamilleEnOr/Game/`) n'importe que `Foundation` : elle est testable
hors de SwiftUI. L'interface ne fait qu'afficher `GameEngine` et lui envoyer des actions
via `GameStore`.

## Ce que fait l'application

1. **Accueil** : nommer les deux familles, lancer la partie, couper le son.
2. **Intro** courte et passable (bouton « Passer » ou toucher l'écran).
3. **Manches 1 à 3** : trois questions tirées au hasard par manche, multiplicateurs
   **×1**, **×2** puis **×3**, le tableau alterne d'une question à l'autre.
4. **Saisie** : la famille tape sa réponse et valide ; trouvée, la ligne se révèle et
   les points entrent dans la banque ; déjà trouvée, elle est signalée sans erreur ;
   absente du tableau, c'est une erreur.
5. **Trois erreurs** : l'équipe adverse peut tenter un **vol** — une seule réponse.
6. **Face à face final** : cinq questions, les réponses restent masquées ; identiques,
   les points sont doublés.
7. **Résultats** : scores additionnés, couronne à la meilleure famille.

Commandes du plateau : **Erreur**, **Changer d'équipe**, **↶ Annuler** (une action),
**Tout révéler**, **Question suivante**. Les noms des familles et le réglage du son sont
mémorisés avec `UserDefaults`.

## Banque de questions

`data/questions.js` reste la source de vérité, partagée avec le site. Après une
modification :

```bash
node ios/tools/export-questions.js
```

Le script réécrit `ios/FamilleEnOr/Resources/questions.json` et rappelle le nombre de
questions, de réponses et les réponses dont les points ne totalisent pas 100.

## Différences avec la version web

- intro d'environ quatre secondes, sans neige ni silhouette de présentateur ;
- pas de raccourcis clavier de l'animateur : les commandes sont des boutons, la touche
  `Entrée` du clavier iOS valide la saisie ;
- sons synthétisés en Swift et joués depuis un WAV en mémoire, au lieu de WebAudio ; le
  générique reprend la même mélodie ;
- la reconnaissance des réponses est la même qu'en JavaScript, jusqu'au même seuil de
  0,78 : elle est vérifiée réponse par réponse contre `app.js`.

## Vérification

```bash
bash ios/verification/run-checks.sh
```

Prérequis : `node` et un compilateur `swiftc` (testé avec Swift 6.1.2). Le script
extrait la reconnaissance de `app.js`, construit les résultats attendus, puis compare
avec l'implémentation Swift :

- décodage de la banque, 20 questions, totaux à 100 points ;
- normalisation de 2 995 propositions ;
- **59 900 comparaisons** de reconnaissance (proposition × question) identiques à la
  version web, plus les scores de similarité au 1e-9 ;
- scénarios du moteur : alternance du tableau, doublons, trois erreurs, vol réussi et
  vol raté, annulation, multiplicateurs, tout révéler, face à face doublé, fin de partie
  et scores finaux ;
- génération des sept sons (en-têtes RIFF/WAVE, durées, échantillons non silencieux).

L'interface SwiftUI ne se compile que dans Xcode ; `xcodebuild` (ci-dessus) est la
vérification à lancer après un changement de vue.

## Publication

L'icône 1024 × 1024 est fournie (`Assets.xcassets/AppIcon`). Avant un envoi sur l'App
Store, il reste à choisir un identifiant de bundle définitif, une équipe de signature,
les captures d'écran, la fiche produit et la mention d'hommage non officiel au jeu
télévisé. L'application ne collecte aucune donnée et ne fait aucun appel réseau.
