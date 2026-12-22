-- Une ligne par constat. Le préfixe de ligne maintient l'ordre dans Vega.
with base as (
    select * from {{ ref('fct_conditions_horaires') }}
),
journee as (
    select * from base where heure between 6 and 19
),
mois_eau as (
    select mois, lower({{ nom_mois('mois') }}) as nom, avg(temperature_eau_c) as temp
    from base where temperature_eau_c is not null group by mois
),
heures as (
    select heure, avg(score_surf) as note,
           100 * avg(cast(brouillard as int64)) as brume
    from journee group by heure
),
profils as (
    select mois, profil, countif(score >= 7) as bonnes, count(*) as total
    from journee
    unpivot include nulls (score for profil in
        (score_debutant as 'Débutant', score_surf as 'Intermédiaire', score_confirme as 'Confirmé'))
    group by mois, profil
),
bilan as (
    select profil, sum(bonnes) as n, sum(total) as total,
        array_agg(struct(mois, bonnes / total as taux)
                  order by bonnes / total desc, mois limit 1)[offset(0)] as pic
    from profils group by profil
),
lignes as (
    select 1 as ordre, format('Du %s au %s   ·   %d relevés horaires   ·   %d jours',
        format_date('%d/%m/%Y', min(jour)),format_date('%d/%m/%Y', max(jour)),
        count(*),count(distinct jour)) as texte from base
    union all
    select case profil when 'Débutant' then 2 when 'Intermédiaire' then 3 else 4 end,
        replace(format('%s   ·   %d h sur %d   (%.1f %%)   ·   Meilleur mois : %s (%.1f %%)',
        profil,n,total,100*n/total,lower({{ nom_mois('pic.mois') }}),100*pic.taux),'.',',')
    from bilan
    union all
    select 5, replace(format('Meilleur score moyen des intermédiaires à %d h : %.1f/10',heure,note),'.',',')
    from (select * from heures order by note desc, heure limit 1)
    union all
    select 6, replace(format('Brouillard entre 6 h et 19 h : pic à %d h (%.1f %%), minimum à %d h (%.1f %%)',
        a.heure,a.brume,b.heure,b.brume),'.',',')
    from (select * from heures where brume is not null order by brume desc,heure limit 1) a
    cross join (select * from heures where brume is not null order by brume,heure limit 1) b
    union all
    select 7, replace(format('Température moyenne de l’eau : de %.1f °C en %s à %.1f °C en %s',
        a.temp,a.nom,b.temp,b.nom),'.',',')
    from (select * from mois_eau order by temp,mois limit 1) a
    cross join (select * from mois_eau order by temp desc,mois limit 1) b
)
select concat(cast(ordre as string),'|',texte) as ligne, ordre, texte from lignes
