-- Couche gold : une ligne par spot et par mois.
--
-- Pour chaque spot, la part des heures de jour ou il fonctionne, mois par
-- mois, sur tout l'historique. C'est la table qui alimente la page
-- "La baie, niveau par niveau" du tableau de bord.

select
    -- Identite du spot
    spot,
    niveau_min,
    niveau_max,
    ordre_sud_nord,

    -- Le mois
    mois,

    -- Nombre d'heures de jour observees ce mois-la
    count(*) as heures_jour,

    -- Nombre d'heures ou le spot fonctionne
    countif(spot_fonctionne) as heures_spot_fonctionne,

    -- Meme chose en pourcentage
    round(countif(spot_fonctionne) / count(*) * 100, 1) as pct_spot_fonctionne

from {{ ref('fct_spots_horaires') }}
group by spot, niveau_min, niveau_max, ordre_sud_nord, mois