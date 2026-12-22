# taghazout-surf-analytics

Pipeline de données sur les conditions de mer à Taghazout (Maroc).
API Open-Meteo → BigQuery → dbt → Looker Studio.

Le but : savoir quand les conditions sont bonnes pour surfer à Taghazout, et pour quel niveau.

**Dashboard :** [Surf à Taghazout](https://lookerstudio.google.com/reporting/35c6ce0c-0e2d-4020-8a93-a16144a7ec72)

![Quelle saison](docs/dashboard-1-saison.png)

![Quand surfer, selon le mois](docs/dashboard-2-heure.png)

![Quel niveau](docs/dashboard-3-niveau.png)

## Données

- **Source** : API Marine d'Open-Meteo (houle, vent, température de l'eau)
- **Historique** : depuis le 1er janvier 2024, jusqu’à J−7 (Africa/Casablanca)
- **Prévisions** : 168 relevés, soit 7 jours glissants
- **Fraîcheur** : collecte relancée tous les jours à 6h UTC par GitHub Actions

## Architecture

```
API Open-Meteo
  -> collecte Python (collecte/, pipeline.py)
  -> BigQuery, dataset taghazout_raw
  -> dbt : staging, puis dimension + faits, puis marts
  -> Looker Studio
```

## Modèles dbt

Schéma en étoile, 7 modèles.

**Staging**

- `stg_conditions_historique`
- `stg_conditions_previsions`

**Dimension et faits**

- `dim_temps` — une ligne par jour
- `fct_conditions_horaires` — une ligne par heure locale

**Marts**

- `mart_synthese_dashboard` — sept lignes pour le bilan, ordonnées par le préfixe du champ ligne. Pour chaque niveau, le taux correspond aux scores ≥ 7/10 entre 6 h et 19 h inclus. Une heure peut compter pour plusieurs niveaux. Les pics mensuels comparent les taux et donnent priorité au premier mois en cas d’égalité. Les températures couvrent les 24 heures.

- `mart_fenetres_horaires` — les créneaux favorables par jour et par tranche horaire
- `mart_previsions_notees` — les prévisions à 7 jours, notées
- `mart_saisonnalite_mensuelle` — la saisonnalité mois par mois

## Dashboard

Cinq pages, une question par page.

1. **Quelle saison** — comment la houle et sa période structurent l'année.
2. **Quand surfer, selon le mois** — une heatmap 12 mois × 14 heures, score moyen par créneau.
3. **Quel niveau** — les fenêtres notées 7/10 ou plus, pour débutant, intermédiaire et expérimenté.
4. **Les 7 prochains jours** — les 168 heures de prévisions, notées heure par heure.
5. **Ce qu'il faut retenir** — les constats, les recommandations par niveau, et les limites de l'analyse.

Chaque page porte une lecture écrite du graphique, pas seulement le graphique.

## Scoring

La note sur 10 n'est pas dans la donnée source, elle est calculée dans dbt.

Trois composantes : `points_taille`, `points_periode`, `points_vent`. Elles donnent `score_surf`,
puis deux variantes selon le niveau, `score_debutant` et `score_confirme`,
et enfin `niveau_favorise` : le niveau qui aurait passé la meilleure session sur ce créneau.

Deux indicateurs dérivés complètent le modèle : `vent_offshore` et `brouillard`.

## Fiabilité

Open-Meteo limite ses appels par adresse IP. Les runners GitHub partagent leurs IP,
donc certains matins l'appel part en timeout sans que le code soit en cause.

Ce qui est en place :

- réessais après 1, 3 puis 5 minutes
- test dbt `test_previsions_fraiches` : si la donnée n'est pas à jour, il remonte dès le lendemain
- relance manuelle possible depuis GitHub Actions

Une collecte ratée ne passe donc pas inaperçue.

## Structure

```
.github/workflows/      collecte quotidienne
collecte/               appels API et chargement BigQuery
transformation/
  taghazout_transform/  projet dbt
docs/                   captures du dashboard
pipeline.py             point d'entrée
requirements.txt
```

## Relancer le projet

```bash
# dépendances
pip install -r requirements.txt

# collecte + chargement dans BigQuery
python pipeline.py

# transformations dbt
cd transformation
dbt run --project-dir taghazout_transform

# tests de qualité
dbt test --project-dir taghazout_transform
```

Il faut un projet GCP avec BigQuery activé et un profil dbt dans `~/.dbt/profiles.yml`.
Aucune clé n'est versionnée : l'authentification passe par un compte de service ignoré par `.gitignore`.

## Stack

Python, pandas, BigQuery, dbt, GitHub Actions, Looker Studio, SQL.

## Maintenance quotidienne

Le pipeline détecte les heures locales manquantes, redemande uniquement les journées concernées et filtre les heures déjà présentes avant ajout. Le délai de sept jours laisse le temps aux archives de se compléter. Le workflow sérialise les lancements. Éviter une seconde écriture manuelle simultanée. Les données déjà présentes ne sont pas corrigées rétroactivement.

Si une archive manque, les prévisions et la transformation continuent, puis le job signale l’échec. Vérifier la date de fin dans la synthèse et relancer le workflow si nécessaire. Tests locaux avec `python -m unittest discover -s tests`.
