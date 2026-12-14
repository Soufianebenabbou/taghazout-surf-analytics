{#
    Les trois barèmes de surf de Taghazout, ecrits une seule fois.

    POURQUOI TROIS SCORES ET PAS UN
    -------------------------------
    Un score unique sur 10 fait une promesse qu'il ne peut pas tenir : il
    suppose que tous les surfeurs veulent la meme vague. C'est faux. Une houle
    de 2,5 metres est la meilleure journee de l'annee pour un confirme et une
    journee impraticable pour un debutant. Le barème historique de ce projet
    recompensait les vagues de 1,0 a 1,8 m : il decrivait donc, sans le dire,
    le point de vue d'un surfeur intermediaire.

    Trois barèmes rendent ce choix explicite au lieu de le cacher.

    D'OU VIENNENT LES SEUILS DE TAILLE
    ----------------------------------
    Premiere version : d'une intuition. C'etait la faiblesse du projet, et
    elle n'etait ecrite nulle part.

    Les seuils ci-dessous sont desormais cales sur les fourchettes de houle
    publiees par les guides de la baie, spot par spot :

        Banana Beach   debutants              houle NW  1,0 a 2,5 m
        Panoramas      debutants a interm.    houle NW  1,0 a 3,0 m
        Hash Point     intermediaires         NW a W    1,5 a 2,5 m
        La Source      intermediaires         NW a W    1,5 a 3,0 m
        Anchor Point   avances a pros         NW        1,5 a 3,0 m
                                              sweet spot 1,2 a 3,0 m
        Killer Point   confirmes a pros       NW        1,8 a 4,0 m (1,8 mini)
        Boilers        confirmes a pros       NW        1,5 a 3,5 m

    Source : immersi-travel.com/spots-surf-taghazout/ et
    oupartirsurfer.com/spot/taghazout-anchor-point/

    CE QUE CES CHIFFRES NE DISENT PAS
    ---------------------------------
    Ces fourchettes se chevauchent presque toutes. Une houle de 2 m fait
    marcher Banana pour un debutant ET Anchor Point pour un expert, le meme
    jour. Ce qui separe les niveaux a Taghazout n'est donc pas la taille de
    la houle mais le fond sur lequel elle casse : sable ou pointe rocheuse.

    Avec un seul point de mesure pour toute la baie, ce modele ne peut pas
    faire cette distinction. Il utilise la taille comme approximation du
    niveau, et place la zone ideale de chaque niveau en BAS de la plage ou
    ses spots fonctionnent.

    Derniere reserve : les guides annoncent de la houle (swell), la colonne
    hauteur_vague_m est une hauteur de vague. Grandeurs proches, pas
    identiques. L'alignement est honnete, pas millimetre.

    CE QUI CHANGE D'UN NIVEAU A L'AUTRE
    -----------------------------------
      - la taille ideale : petite pour le debutant, grosse pour le confirme ;
      - la periode de houle : une houle longue est puissante, donc un atout
        pour le confirme et un danger pour le debutant -- le barème debutant
        recompense les houles COURTES ;
      - la tolerance au vent : un confirme passe dans du clapot, pas un
        debutant.

    Contrairement aux seuils de taille, la periode et le vent ne sont pas une
    convention : une houle longue est reellement plus puissante, un vent
    offshore nettoie reellement la face de la vague. Ces deux parties tiennent
    sans source exterieure.

    Chaque barème totalise 10 points, pour que les trois courbes soient
    comparables sur un meme graphique.

    LA REGLE COMMUNE
    ----------------
    Les trois scores tombent a 0 entre 20 h et 5 h. On ne surfe pas la nuit,
    et c'est cette convention qui oblige les marts a ne moyenner que les
    heures de jour (voir mart_saisonnalite_mensuelle).

    LIMITE ASSUMEE
    --------------
    Taghazout n'est pas un spot mais une baie : Panoramas est douce, Anchor
    Point ne l'est pas. La collecte porte sur un seul point de coordonnees.
    Ces scores decrivent donc les conditions de la baie, pas le bon spot du
    jour.
#}

{% macro scores_par_niveau() %}

    -- ------------------------------------------------------------------
    -- INTERMEDIAIRE : 4 (taille) + 3 (periode) + 3 (vent)
    -- Zone ideale calee sur Hash Point (1,5 a 2,5 m) et La Source
    -- (1,5 a 3,0 m). En dessous de 1 m, ses spots ne lui donnent rien :
    -- c'est une journee de debutant, pas une journee d'intermediaire.
    -- ------------------------------------------------------------------

    case
        when hauteur_vague_m < 1.0 then 0   -- trop petit, journee de debutant
        when hauteur_vague_m < 1.5 then 2
        when hauteur_vague_m < 2.5 then 4   -- la zone ideale
        when hauteur_vague_m < 3.0 then 3
        else 1                              -- au-dela, ses spots deviennent engages
    end as points_taille,

    case
        when periode_houle_s < 7 then 0
        when periode_houle_s < 9 then 1
        when periode_houle_s < 11 then 2
        else 3
    end as points_periode,

    case
        when vent_offshore and vent_kmh < 10 then 3
        when vent_offshore and vent_kmh < 20 then 2
        when not vent_offshore and vent_kmh < 10 then 1
        else 0
    end as points_vent,

    -- ------------------------------------------------------------------
    -- DEBUTANT : 5 (taille) + 3 (vent) + 2 (houle courte)
    -- Cherche de la mousse praticable : assez de vague pour se lever,
    -- assez peu pour ne pas se faire rincer.
    -- Zone ideale calee sur le bas de la plage de Banana Beach et de
    -- Panoramas, qui marchent des 1 m. Au-dela de 2,5 m ces deux spots
    -- sortent de leur fourchette : plus rien pour un debutant.
    -- ------------------------------------------------------------------

    case
        when heure not between 6 and 19 then 0
        else (
            case
                when hauteur_vague_m < 0.3 then 0   -- plat, rien a prendre
                when hauteur_vague_m < 0.5 then 2
                when hauteur_vague_m < 1.0 then 4
                when hauteur_vague_m < 1.5 then 5   -- la zone ideale
                when hauteur_vague_m < 2.0 then 3
                when hauteur_vague_m < 2.5 then 1
                else 0                              -- trop gros, dangereux
            end
            + case
                when vent_offshore and vent_kmh < 10 then 3
                when vent_offshore and vent_kmh < 20 then 2
                when not vent_offshore and vent_kmh < 10 then 1
                else 0
            end
            + case
                when periode_houle_s < 9 then 2     -- houle courte, peu de force
                when periode_houle_s < 11 then 1
                else 0                              -- houle longue, trop puissante
            end
        )
    end as score_debutant,

    -- ------------------------------------------------------------------
    -- CONFIRME : 5 (taille) + 3 (periode) + 2 (vent)
    -- Cherche de la puissance : une grosse vague portee par une houle
    -- longue. Le vent compte moins, il sait faire avec.
    -- Seuils inchanges : ils tombaient deja sur les fourchettes publiees.
    -- 1,2 m est le bas du sweet spot d'Anchor Point, 1,8 m le minimum
    -- annonce pour Killer Point, et au-dela de 2,5 m on est dans la plage
    -- haute de Killer et de Boilers.
    -- ------------------------------------------------------------------

    case
        when heure not between 6 and 19 then 0
        else (
            case
                when hauteur_vague_m < 1.2 then 0   -- trop petit, sans interet
                when hauteur_vague_m < 1.8 then 2   -- Anchor commence a marcher
                when hauteur_vague_m < 2.5 then 4   -- Killer atteint son minimum
                else 5                              -- la zone ideale
            end
            + case
                when periode_houle_s < 9 then 0
                when periode_houle_s < 11 then 1
                when periode_houle_s < 13 then 2
                else 3                              -- houle longue, puissante
            end
            + case
                when vent_offshore and vent_kmh < 25 then 2
                when vent_offshore then 1
                when not vent_offshore and vent_kmh < 15 then 1
                else 0
            end
        )
    end as score_confirme

{% endmacro %}