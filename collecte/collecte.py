"""
Collecte Taghazout (houle + meteo) -> BigQuery (zone raw)

Ce script fait UNE seule chose : recopier ce que les API Open-Meteo renvoient
dans BigQuery, sans rien transformer. Le nettoyage viendra apres.

Deux tables, deux comportements differents, et c'est voulu :
  - historique  : ajout par heure locale manquante. On ajoute a la suite, jamais on
                  n'ecrase. Une mesure passee ne change plus.
  - previsions  : REPLACE. Une prevision perimee n'a aucune valeur, la
                  remplacer est le bon comportement.

AVANT DE LANCER
---------------
Creer un fichier .env a la racine, contenant :
    GCP_PROJECT_ID=taghazout-surf
"""

import hashlib
import json
import logging
import os
import time
from zoneinfo import ZoneInfo
from datetime import datetime, timedelta, timezone

import pandas as pd
import pandas_gbq
import requests
from dotenv import load_dotenv
from google.api_core.exceptions import NotFound
from google.cloud import bigquery

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

load_dotenv()

# L'identifiant du projet depend du compte GCP : il vient du .env, pas du code.
PROJET_GCP = os.getenv("GCP_PROJECT_ID")
if not PROJET_GCP:
    raise RuntimeError(
        "GCP_PROJECT_ID manquant. Ajoutez-le dans un fichier .env a la racine."
    )

# Coordonnees de Taghazout (Maroc)
LATITUDE = 30.5450
LONGITUDE = -9.7100
FUSEAU = "Africa/Casablanca"

# Periode de l'historique
DATE_DEBUT = "2024-01-01"
DELAI_ARCHIVE_JOURS = 7

# Nombre de jours de prevision
JOURS_PREVISION = 7

# Nombre d'essais par appel d'API avant d'abandonner
TENTATIVES_MAX = 4

# Delai d'attente maximal d'une reponse, en secondes.
DELAI_MAX_S = 120

# L'historique est demande par tranches de cette duree, et non d'un bloc.
# Open-Meteo applique ses quotas PAR ADRESSE IP et pondere selon le volume
# demande : une requete de deux ans sur huit variables est l'une des plus
# lourdes possibles, et c'est la premiere a se faire etrangler. Sur un runner
# GitHub, dont l'IP est partagee par des milliers de jobs, elle ne passe pas.
# Deux requetes legeres passent la ou une lourde est refusee.
TRANCHE_HISTORIQUE_JOURS = 365

PAUSE_ENTRE_APPELS_S = 20

# Attentes entre deux tentatives, en secondes.
#
# Avant, l'attente doublait : 2, 4, 8 secondes. Trop court. Le quota
# d'Open-Meteo ne se recharge pas a la seconde, et surtout il se compte par
# adresse IP : pendant une meme execution, l'adresse du runner ne change
# jamais. Reessayer huit secondes plus tard, c'est frapper a la meme porte.
#
# Une minute, puis trois, puis cinq : assez pour qu'une limite par minute se
# recharge, assez court pour ne pas immobiliser le job plus de dix minutes.
# Au-dela, ce n'est plus un hoquet : c'est que l'adresse est bloquee pour
# l'heure, et seule une execution ulterieure -- sur une autre machine, donc
# une autre adresse -- a une chance de passer.
ATTENTES_ENTRE_TENTATIVES_S = [60, 180, 300]

DATASET = "taghazout_raw"

client = bigquery.Client(project=PROJET_GCP)

# Variables de houle
VARIABLES_MER = [
    "wave_height",
    "wave_period",
    "wave_direction",
    "swell_wave_height",
    "swell_wave_period",
    "sea_surface_temperature",
]

# Variables meteo
VARIABLES_METEO = [
    "temperature_2m",
    "wind_speed_10m",
    "wind_direction_10m",
    "wind_gusts_10m",
    "precipitation",
    "relative_humidity_2m",
    "dew_point_2m",
    "cloud_cover_low",
]


def appeler_api(url, variables, parametres_specifiques):
    """Appelle une API Open-Meteo et renvoie son tableau horaire.

    L'appel est retente en cas d'echec reseau. Une panne passagere chez
    Open-Meteo ne doit pas faire echouer toute l'execution du matin : sans
    reessai, la collecte, les transformations et les tests tombent avec elle.

    Les attentes sont longues -- une minute, puis trois, puis cinq -- et non
    de quelques secondes. Open-Meteo limite par adresse IP, pas par projet :
    quand la limite est atteinte, elle se recharge a l'echelle de la minute,
    pas de la seconde. Reessayer huit secondes plus tard ne sert a rien.
    """
    parametres = {
        "latitude": LATITUDE,
        "longitude": LONGITUDE,
        "hourly": ",".join(variables),
        "timezone": FUSEAU,
        **parametres_specifiques,
    }

    reponse = None
    for tentative in range(1, TENTATIVES_MAX + 1):
        try:
            reponse = requests.get(url, params=parametres, timeout=DELAI_MAX_S)
            reponse.raise_for_status()
            break
        except requests.RequestException as erreur:
            if tentative == TENTATIVES_MAX:
                raise RuntimeError(
                    f"{url} injoignable apres {TENTATIVES_MAX} tentatives : {erreur}"
                ) from erreur
            attente = ATTENTES_ENTRE_TENTATIVES_S[tentative - 1]
            logger.warning(
                f"Tentative {tentative}/{TENTATIVES_MAX} echouee sur {url} "
                f"({type(erreur).__name__}). Nouvel essai dans {attente} s."
            )
            time.sleep(attente)

    df = pd.DataFrame(reponse.json()["hourly"])

    # Une reponse vide ne doit pas passer en silence : sans ce controle, le
    # script chargerait zero ligne en affichant un message de succes.
    if df.empty:
        raise RuntimeError(f"Reponse vide de {url}")

    logger.info(f"{len(df):>6} lignes recues de {url}")

    # On espace les appels plutot que d'attendre de se faire couper.
    time.sleep(PAUSE_ENTRE_APPELS_S)

    return df


def fusionner(mer, meteo):
    """Fusionne houle et meteo sur l'heure, et verifie qu'aucune n'est perdue.

    Un inner join ne garde que les heures presentes dans les DEUX tableaux.
    Si les deux API ne couvrent pas exactement la meme plage, des heures
    disparaissent sans aucun message. On surveille donc le volume plutot que
    de faire confiance.
    """
    fusion = mer.merge(meteo, on="time", how="inner")

    attendu = min(len(mer), len(meteo))
    if len(fusion) < attendu:
        logger.warning(
            f"{attendu - len(fusion)} heure(s) perdue(s) a la fusion : "
            f"mer={len(mer)}, meteo={len(meteo)}, fusion={len(fusion)}"
        )

    return fusion


def tranches_de_periode(date_debut, date_fin, jours):
    """Decoupe une periode en tranches successives de `jours` jours.

    Renvoie des couples (debut, fin) au format AAAA-MM-JJ, bornes comprises,
    la derniere tranche s'arretant exactement sur date_fin.
    """
    debut = datetime.fromisoformat(date_debut).date()
    fin = datetime.fromisoformat(date_fin).date()

    while debut <= fin:
        borne = min(debut + timedelta(days=jours - 1), fin)
        yield debut.isoformat(), borne.isoformat()
        debut = borne + timedelta(days=1)


def collecter_historique(debut, fin):
    """Ne valider que des journées complètes, dans le fuseau du rapport."""
    params = {"start_date": debut, "end_date": fin}
    mer = appeler_api("https://marine-api.open-meteo.com/v1/marine", VARIABLES_MER, params)
    meteo = appeler_api("https://archive-api.open-meteo.com/v1/archive", VARIABLES_METEO, params)
    attendu = pd.date_range(debut, pd.Timestamp(fin) + pd.Timedelta(days=1),
                            freq="h", inclusive="left")
    for df, colonnes in [(mer, VARIABLES_MER), (meteo, VARIABLES_METEO)]:
        if not pd.DatetimeIndex(df["time"]).equals(attendu) or df[colonnes].isna().any().any():
            raise ValueError(f"Archive incomplète ou dupliquée du {debut} au {fin}")
    return fusionner(mer, meteo)


def collecter_previsions():
    """Houle (Marine) + meteo (Forecast), sur les prochains jours."""
    duree = {"forecast_days": JOURS_PREVISION}

    mer = appeler_api(
        "https://marine-api.open-meteo.com/v1/marine", VARIABLES_MER, duree
    )
    meteo = appeler_api(
        "https://api.open-meteo.com/v1/forecast", VARIABLES_METEO, duree
    )

    return fusionner(mer, meteo)


def calculer_hash(ligne):
    """Empreinte unique d'une ligne.

    sort_keys=True trie les cles pour que deux lignes identiques donnent
    toujours exactement la meme chaine, donc toujours le meme hash.
    """
    texte = json.dumps(ligne, sort_keys=True, default=str, ensure_ascii=False)
    return hashlib.sha256(texte.encode("utf-8")).hexdigest()


def enrichir(df):
    """Ajoute row_hash puis inserted_at, dans cet ordre."""
    df = df.copy()

    # La colonne time arrive en texte : on la convertit en vraie date-heure.
    df["time"] = pd.to_datetime(df["time"])

    # Le hash porte sur la mesure seule, donc AVANT inserted_at. Sinon deux
    # executions a deux heures differentes donneraient deux hash differents
    # pour la meme donnee, et on ne detecterait plus les doublons.
    df["row_hash"] = df.apply(lambda ligne: calculer_hash(ligne.to_dict()), axis=1)
    df["inserted_at"] = datetime.now(timezone.utc)

    return df


def heures_existantes():
    try:
        sql = f"SELECT time FROM `{PROJET_GCP}.{DATASET}.historique`"
        return {r.time for r in client.query(sql).result()}
    except NotFound:
        return set()


def plages_manquantes(existantes, debut, fin):
    """Regrouper les jours incomplets, même au milieu de l'historique."""
    jour = datetime.fromisoformat(debut)
    borne = datetime.fromisoformat(fin)
    premier = None
    while jour <= borne:
        manque = any(jour + timedelta(hours=h) not in existantes for h in range(24))
        if manque and premier is None:
            premier = jour
        if premier is not None and (not manque or jour == borne):
            dernier = jour if manque else jour - timedelta(days=1)
            yield from tranches_de_periode(premier.date().isoformat(),
                                           dernier.date().isoformat(),
                                           TRANCHE_HISTORIQUE_JOURS)
            premier = None
        jour += timedelta(days=1)


def actualiser_historique():
    fin = (datetime.now(ZoneInfo(FUSEAU)).date() - timedelta(days=DELAI_ARCHIVE_JOURS))
    existantes = heures_existantes()
    for debut, dernier in plages_manquantes(existantes, DATE_DEBUT, fin.isoformat()):
        df = enrichir(collecter_historique(debut, dernier))
        nouvelles = df[~df["time"].isin(existantes)]
        if not nouvelles.empty:
            pandas_gbq.to_gbq(nouvelles, destination_table=f"{DATASET}.historique",
                              project_id=PROJET_GCP, if_exists="append")
            logger.info("%s à %s : %d heures ajoutées", debut, dernier, len(nouvelles))


def charger_previsions(df):
    """Remplace integralement la table : une prevision perimee ne sert a rien."""
    pandas_gbq.to_gbq(
        df,
        destination_table=f"{DATASET}.previsions",
        project_id=PROJET_GCP,
        if_exists="replace",
    )
    logger.info(f"Previsions : {len(df)} lignes chargees.")


def main():
    charger_previsions(enrichir(collecter_previsions()))
    actualiser_historique()


if __name__ == "__main__":
    main()
