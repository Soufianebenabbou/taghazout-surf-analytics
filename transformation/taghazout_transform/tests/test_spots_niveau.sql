-- Même population et même barème que page 5, sans jointure sur l'heure.
with attendus as (
    select mois, count(*) as total,
        countif(score_debutant >= 7) as debutant,
        countif(score_surf >= 7) as intermediaire,
        countif(score_confirme >= 7) as confirme
    from {{ ref('fct_conditions_horaires') }}
    where heure between 6 and 19
    group by mois
),
controle as (
    select s.spot, a.mois, a.total,
        case s.niveau_min when 'Débutant' then a.debutant
            when 'Intermédiaire' then a.intermediaire
            when 'Confirmé' then a.confirme end as bonnes
    from {{ ref('spots_taghazout') }} s cross join attendus a
)
select spot, mois
from controle full join {{ ref('mart_spots_mensuel') }} using (spot, mois)
qualify count(*) over (partition by spot, mois) != 1
    or total is null or bonnes is null or heures_jour is null
    or heures_jour != total or heures_incompletes != 0
    or heures_niveau_seul != bonnes
    or heures_spot_fonctionne > least(heures_hauteur_seule, bonnes)
    or heures_spot_fonctionne < greatest(0, heures_hauteur_seule + bonnes - total)
    or pct_spot_fonctionne != round(100 * heures_spot_fonctionne / total, 1)
