select count(*) as anomalie from {{ ref('mart_synthese_dashboard') }}
having count(*) != 7 or count(distinct ordre) != 7 or count(ligne) != 7
