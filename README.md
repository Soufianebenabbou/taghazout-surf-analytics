# Surf à Taghazout · Quand, où et à quelle heure surfer ?

[Explorer le tableau de bord interactif](https://datastudio.google.com/reporting/35c6ce0c-0e2d-4020-8a93-a16144a7ec72)

Peut-on conseiller le même mois à quelqu’un qui apprend à surfer et à quelqu’un qui cherche une houle plus puissante ? Ce projet compare les conditions de la baie de Taghazout, au Maroc, pour trois niveaux de pratique et sept spots.

Le tableau de bord associe les relevés horaires depuis janvier 2024 aux prévisions sur sept jours. Python collecte les données, BigQuery les stocke, dbt calcule les scores et Looker Studio présente les résultats.

## Un exemple de lecture

Sur les données du 1er janvier 2024 au 16 décembre 2026, **juillet** arrive en tête pour les débutants à l’échelle de la baie. Le score atteint au moins 7/10 pendant 70,0 % des heures de jour (de 6 h à 19 h incluses dans le modèle). Si l’on ajoute la plage de hauteur de Banana Beach ou de Panoramas, **mai** passe devant juillet.

| Critère pour les débutants | Mai | Juillet |
| --- | ---: | ---: |
| Score de la baie ≥ 7/10 | 62,5 % | 70,0 % |
| Même score et hauteur compatible avec Banana Beach ou Panoramas | 39,9 % | 35,5 % |

Pour chacun des deux spots, 520 heures sur 1 302 remplissent les deux critères en mai, contre 462 sur 1 302 en juillet. Les taux sont identiques parce que les deux plages commencent à 1 m et que le score débutant ne peut plus atteindre 7/10 dès 2 m. La différence entre leurs plafonds (2,5 m et 3 m) n’intervient donc pas dans le calcul.

Le classement du rapport évolue avec les données.

## Parcourir les cinq pages

Les captures des pages 1 et 4 datent du 25 décembre 2026, celles des pages 2, 3 et 5 du 24 décembre 2026. Cliquez sur une image pour ouvrir la page correspondante dans le tableau de bord interactif.

### 1. Quelle saison ?

Comparer le score intermédiaire, la hauteur des vagues, la température de l’eau et le brouillard.

[![Page 1 — Taghazout au rythme du surf, quatre indicateurs et quatre courbes mensuelles](docs/dashboard-1-saison.png)](https://datastudio.google.com/reporting/35c6ce0c-0e2d-4020-8a93-a16144a7ec72/page/NcZCG)

### 2. Quelle heure ?

Croiser les scores moyens de 6 h à 19 h avec la fréquence du brouillard sur 24 heures.

[![Page 2 — Scores par mois et par heure et évolution du brouillard sur une journée](docs/dashboard-2-horaires.jpg)](https://datastudio.google.com/reporting/35c6ce0c-0e2d-4020-8a93-a16144a7ec72/page/p_l1zbdhw08d)

### 3. Quel niveau ?

Comparer les sept spots au fil des mois et les localiser sur la carte de la baie.

[![Page 3 — Meilleurs mois pour trois niveaux, tableau des sept spots et carte de la baie](docs/dashboard-3-spots.jpg)](https://datastudio.google.com/reporting/35c6ce0c-0e2d-4020-8a93-a16144a7ec72/page/p_e476u2508d)

### 4. Les 7 prochains jours

Repérer la meilleure note de chaque journée et les créneaux correspondants. Cette capture couvre la semaine du 25 au 31 décembre 2026. Ouvrez la page interactive pour consulter les dernières prévisions.

[![Page 4 — Prévisions du 25 au 31 décembre 2026 et notes de surf heure par heure](docs/dashboard-4-previsions.jpg)](https://datastudio.google.com/reporting/35c6ce0c-0e2d-4020-8a93-a16144a7ec72/page/p_ap721cw18d)

### 5. Ce qu’il faut retenir

Retrouver les résultats par niveau, les recommandations et les limites de l’analyse.

[![Page 5 — Bilan des heures favorables pour les débutants, les intermédiaires et les confirmés](docs/dashboard-5-synthese.jpg)](https://datastudio.google.com/reporting/35c6ce0c-0e2d-4020-8a93-a16144a7ec72/page/p_3tykyhb39d)

## Comment lire les pourcentages

Les observations météo et marines proviennent des [API Open-Meteo](https://open-meteo.com/). Le projet calcule une note sur 10 pour chaque profil à partir de la hauteur des vagues, de la période et du vent. Le champ `score_surf` correspond au profil intermédiaire. Les deux autres profils utilisent `score_debutant` et `score_confirme`.

- **Baie, page 5.** Pour chaque profil, on divise le nombre d’heures notées au moins 7/10 par le nombre total d’heures observées entre 6 h et 19 h incluses. La carte « Top heures » de la page 1 reprend ce calcul pour le profil intermédiaire. Chaque heure a le même poids, quelle que soit la durée du mois. Une même heure peut convenir à plusieurs profils.
- **Spot, page 3.** Le dénominateur reste le même. L’heure doit aussi respecter la plage de hauteur du spot. Le niveau minimum du guide détermine le profil affiché. Panoramas figure ainsi parmi les débutants et reste également accessible aux intermédiaires selon le guide.
- **Brouillard.** La page 1 décrit la plage de 6 h à 19 h. La page 2 montre chaque heure de la journée. L’indicateur estime les conditions propices au brouillard à partir de l’humidité et du point de rosée.
- **Température de l’eau.** Les moyennes mensuelles couvrent les 24 heures.

Le [guide des sept spots d’Immersi Travel](https://immersi-travel.com/spots-surf-taghazout/) fournit les niveaux et les plages de houle repris dans [la table des spots](transformation/taghazout_transform/seeds/spots_taghazout.csv). Le projet calcule les pourcentages mensuels à partir des relevés horaires.

### Limites

Un seul point de mesure représente la baie. Le modèle utilise la hauteur des vagues comme approximation de la houle décrite dans les guides. Il ne restitue pas la transformation des vagues sur chaque fond, la marée ou la fréquentation. Les résultats estiment la fréquence de conditions favorables. Ils ne garantissent pas la sécurité d’une session. Un mois incomplet peut encore modifier le classement.

Les fourchettes de houle de La Source, d’Anchor Point et de Boilers se chevauchent. En février, la hauteur seule convient aux trois spots pendant 47,1 % des heures de jour. Avec le seuil de 7/10, le taux atteint 25,9 % à La Source (intermédiaire) et 15,3 % à Anchor Point et à Boilers (confirmé).

## Architecture et modèles

Open-Meteo → Python et pandas → BigQuery → dbt → Looker Studio

| Étape | Modèles dbt | Résultat |
| --- | --- | --- |
| Préparation | `stg_conditions_historique`, `stg_conditions_previsions` | Unités, dates et indicateurs communs |
| Temps | `dim_temps` | Une ligne par jour |
| Relevés | `fct_conditions_horaires`, `fct_spots_horaires` | Scores horaires et compatibilité de hauteur par spot |
| Exploration | `mart_saisonnalite_mensuelle`, `mart_fenetres_horaires` | Comparaisons par mois et par heure |
| Spots | `mart_spots_mensuel` | Taux combiné, hauteur seule et score seul |
| Prévisions | `mart_previsions_notees` | Notes horaires sur les sept jours collectés |
| Synthèse | `mart_synthese_dashboard` | Sept lignes de constats recalculées |

## Mise à jour et qualité

GitHub Actions programme une collecte quotidienne à **00 h 17 UTC**. L’heure réelle de démarrage peut varier. Le projet travaille en heure locale de Casablanca. Les archives remontent au 1er janvier 2024, avec un délai de sept jours. Le pipeline recherche les heures absentes et ajoute uniquement les relevés manquants. Les prévisions sont remplacées à chaque collecte.

Les appels à Open-Meteo sont relancés après 1, 3 puis 5 minutes en cas d’échec. Les tests dbt contrôlent notamment la fraîcheur des prévisions, les scores et la cohérence entre les résultats par spot et par niveau. Si la collecte des archives échoue, le pipeline poursuit les transformations puis signale l’erreur. Vérifier les dates affichées avant de relancer le workflow manuellement.

## Exécution

Le projet requiert Python 3.12, un projet Google Cloud avec BigQuery actif et une authentification autorisée. Définir `GCP_PROJECT_ID` dans un fichier local `.env` et vérifier les sources, la région et la cible dbt avant tout chargement. Les identifiants restent hors du dépôt.

Depuis la racine du projet, installer les dépendances et exécuter les tests locaux.

```bash
pip install -r requirements.txt
python -m unittest discover -s tests
```

Pour une exécution complète, configurer le profil dbt puis lancer la collecte et les transformations. Cette commande écrit dans BigQuery et remplace les prévisions. Éviter une exécution simultanée avec GitHub Actions.

```bash
export DBT_PROFILES_DIR="$PWD/transformation/taghazout_transform"
python pipeline.py
```

La collecte se trouve dans `collecte/`, les modèles et les tests SQL dans `transformation/taghazout_transform/`, les captures dans `docs/` et la planification dans `.github/workflows/pipeline.yml`.
