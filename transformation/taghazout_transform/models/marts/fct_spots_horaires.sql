-- Couche gold : une ligne par heure de jour ET par spot.
--
-- Pour chaque heure de jour de l'historique, on regarde les sept spots de
-- la baie et on dit, pour chacun, s'il fonctionne : la hauteur de vague
-- mesuree doit etre comprise dans la fourchette de houle publiee par les
-- guides (seed spots_taghazout). Le resultat est binaire : oui ou non.

-- Les heures de jour (meme definition que le reste du projet : 6h-19h)
with heures as (
    select
        horodatage,
        mois,
        heure,
        hauteur_vague_m
    from {{ ref('fct_conditions_horaires') }}
    where heure between 6 and 19
),

-- La table de reference des spots
spots as (
    select * from {{ ref('spots_taghazout') }}
)

-- Chaque heure croisee avec chaque spot (7 lignes par heure)
select
    heures.horodatage,
    heures.mois,
    heures.heure,
    heures.hauteur_vague_m,
    spots.spot,
    spots.niveau_min,
    spots.niveau_max,
    spots.ordre_sud_nord,
    spots.houle_min_m,
    spots.houle_max_m,

    -- Le spot fonctionne si la vague est dans sa fourchette
    heures.hauteur_vague_m between spots.houle_min_m and spots.houle_max_m
        as spot_fonctionne

from heures
cross join spots