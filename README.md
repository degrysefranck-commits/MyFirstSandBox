# Coach Personnel IA

Une application de coaching personnel inspirée de Fabulous et coach.me : chaque utilisateur
signé a un **coach IA proactif** qui génère un check-in quotidien (une question + une
micro-action), discute avec lui dans un chat, et suit sa progression (streak, routines).

L'application est une **Mistral App** : une page web servie par l'API, une API FastAPI, une
base Postgres managée et un worker Workflows, le tout dans `coach-app/`.

## Structure

```
coach-app/
├── apps/
│   ├── api/      FastAPI : routes /api/v1 (profile, routines, checkins, chat) + page web à /api
│   └── worker/   Workflows : daily-checkin (par utilisateur) et morning-checkins (fan-out du matin)
├── packages/py/
│   ├── db/       Modèles SQLModel (profile, routine, checkin, message), migration, accessors
│   └── env/      Settings, dont env/coaching.py (COACH_MODEL)
└── scripts/create_schedule.py   crée le schedule quotidien (08:00 Europe/Paris)
```

## Fonctionnement

1. **Onboarding** : l'utilisateur choisit 1 à 3 objectifs (`PUT /api/v1/profile`).
2. **Chaque matin**, le schedule démarre le workflow `morning-checkins`, qui lance un
   `daily-checkin` par utilisateur onboardé : le coach génère la question et la
   micro-action du jour, stockées en base.
3. **À la demande**, `POST /api/v1/checkins/generate` génère le check-in immédiatement, et
   `POST /api/v1/chat` discute avec le coach (historique conservé, prompt système avec
   garde-fous dans `apps/worker/src/worker/coaching.py`).
4. **Suivi** : `GET /api/v1/checkins/summary/stats` renvoie la streak et les totaux.

L'accès est assuré par la gateway Apps de Studio : chaque route `/api/v1` exige un caller
signé, et les données sont cloisonnées par utilisateur (claim `sub` du token).

## Développement local

```bash
cd coach-app
mistral login
# renseigner MISTRAL_API_KEY dans .env (jamais commité)
bun run install-all
mistral dev        # gateway local, API, worker, Postgres (Docker requis)
```

Ouvrir l'URL affichée (ex. `http://coach-app.apps.localhost:8080`).

## Déploiement

```bash
cd coach-app
git add -A && git commit -m "feat: app de coaching personnel" && git push
mistral deploy     # build depuis le commit poussé (Mistral GitHub App requis sur le dépôt)
bash tools/uv.sh run --all-packages python scripts/create_schedule.py
```

Prérequis : la **Mistral GitHub App** installée sur ce dépôt, GitHub connecté dans Studio, et
un plan avec pay-as-you-go ou Enterprise (les apps et déploiements managés sont sinon refusés).

## Tests

```bash
cd coach-app
bash tools/uv.sh run --all-packages pytest apps/api/tests packages/py/db/tests/test_migration_set.py
bunx nx run worker:semgrep
```

Les évaluations automatiques (AI Studio) demandent une organisation Enterprise ; en attendant,
la qualité du coach se vérifie par revue manuelle des cas de test sur des profils synthétiques.
