-- Page 3. Même score et mêmes heures que mart_synthese_dashboard (page 5).
-- Le niveau minimum définit le groupe affiché, y compris pour Panoramas.
-- La hauteur mesurée dans la baie est une approximation de la houle du guide.
with par_heure as (
    select
        s.spot, s.niveau_min, s.niveau_max, s.ordre_sud_nord, s.mois,
        s.spot_fonctionne as hauteur_compatible,
        case s.niveau_min
            when 'Débutant' then c.score_debutant
            when 'Intermédiaire' then c.score_surf
            when 'Confirmé' then c.score_confirme
        end as score_niveau
    from {{ ref('fct_spots_horaires') }} s
    left join {{ ref('fct_conditions_horaires') }} c using (horodatage)
),
mensuel as (
    select spot, niveau_min, niveau_max, ordre_sud_nord, mois,
        count(*) as heures_jour,
        countif(hauteur_compatible and score_niveau >= 7) as heures_spot_fonctionne,
        countif(hauteur_compatible) as heures_hauteur_seule,
        countif(score_niveau >= 7) as heures_niveau_seul,
        countif(score_niveau is null or hauteur_compatible is null) as heures_incompletes
    from par_heure
    group by spot, niveau_min, niveau_max, ordre_sud_nord, mois
)
select spot, niveau_min, niveau_max, ordre_sud_nord, mois, heures_jour,
    heures_spot_fonctionne,
    -- Nom conservé pour les graphiques existants. Ancien calcul disponible ci-dessous.
    round(100 * heures_spot_fonctionne / heures_jour, 1) as pct_spot_fonctionne,
    heures_hauteur_seule,
    round(100 * heures_hauteur_seule / heures_jour, 1) as pct_hauteur_seule,
    heures_niveau_seul,
    round(100 * heures_niveau_seul / heures_jour, 1) as pct_niveau_seul,
    heures_incompletes
from mensuel
